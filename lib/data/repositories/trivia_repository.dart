import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;

import '../../core/errors/trivia_exception.dart';
import '../datasources/local/app_database.dart';
import '../datasources/remote/trivia_api.dart';
import '../models/category_model.dart';
import '../models/question_model.dart';

/// Categories and questions for the game, online or offline.
///
/// Online: answers come from the API and are saved in `categories` and
/// `cached_questions`. Offline (or when the API fails): answers come from the
/// cache, and a category's questions are not repeated until all of them were
/// played, then the rotation starts again.
class TriviaRepository {
  TriviaRepository({
    required this._database,
    required this._api,
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random();

  final AppDatabase _database;
  final TriviaApi _api;
  final DateTime Function() _clock;
  final Random _random;

  /// True when the last answer came from the cache.
  bool get isOffline => _offline;
  bool _offline = false;

  Future<List<Category>> getCategories() async {
    try {
      final List<Category> categories = await _api.fetchCategories();
      final int now = _now();
      await _database.categories.upsertAll([
        for (final Category category in categories)
          {...category.toMap(), 'last_updated': now},
      ]);
      _offline = false;
      return categories;
    } on TriviaApiException catch (error) {
      debugPrint('Categories from cache: $error');
    }

    _offline = true;
    final List<Map<String, Object?>> rows = await _database.categories
        .findAll();
    if (rows.isEmpty) {
      throw const NoCategoriesException();
    }
    return rows.map(Category.fromMap).toList();
  }

  /// [categoryId] null means any category, [difficulty] null any difficulty.
  Future<List<Question>> getQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    try {
      final List<Question> questions = await _api.fetchQuestions(
        amount: amount,
        categoryId: categoryId,
        difficulty: difficulty,
      );
      await _cache(questions, categoryId);
      _offline = false;
      return questions;
    } on TriviaApiException catch (error) {
      debugPrint('Questions from cache: $error');
    }

    _offline = true;
    return _fromCache(amount, categoryId, difficulty);
  }

  Future<void> _cache(List<Question> questions, int? categoryId) async {
    // Any-category answers only carry the category name
    final Map<String, int> idsByName = {
      for (final Map<String, Object?> row
          in await _database.categories.findAll())
        row['name']! as String: row['id']! as int,
    };

    final List<Map<String, Object?>> rows = [];
    for (final Question question in questions) {
      final int? id = categoryId ?? idsByName[question.category];
      if (id == null) {
        continue;
      }
      rows.add({
        'id': question.id,
        'type': question.type,
        'category_id': id,
        'difficulty': question.difficulty,
        'question': question.question,
        'correct_answer': question.correctAnswer,
        'incorrect_answers': jsonEncode(question.incorrectAnswers),
      });
    }
    await _database.cachedQuestions.insertAll(rows);
  }

  Future<List<Question>> _fromCache(
    int amount,
    int? categoryId,
    String? difficulty,
  ) async {
    final dao = _database.cachedQuestions;

    final int total = await dao.countAll(categoryId, difficulty: difficulty);
    if (total < amount) {
      throw NotEnoughQuestionsException(needed: amount, available: total);
    }

    final int now = _now();
    final List<Map<String, Object?>> rows = [
      ...await dao.findUnused(
        categoryId,
        difficulty: difficulty,
        limit: amount,
      ),
    ];

    if (rows.length < amount) {
      // Every question was played: start a new rotation with the last unused
      // ones, then fill up with questions not in this game
      await dao.resetCategory(categoryId, difficulty: difficulty);
      await dao.markUsed(_ids(rows), now);
      rows.addAll(
        await dao.findUnused(
          categoryId,
          difficulty: difficulty,
          limit: amount - rows.length,
        ),
      );
    }
    await dao.markUsed(_ids(rows), now);

    return [
      for (final Map<String, Object?> row in rows) await _toQuestion(row),
    ];
  }

  Future<Question> _toQuestion(Map<String, Object?> row) async {
    final Map<String, Object?>? category = await _database.categories.findById(
      row['category_id']! as int,
    );
    final List<String> incorrect = List<String>.from(
      jsonDecode(row['incorrect_answers']! as String) as List<dynamic>,
    );
    final List<String> options = [
      ...incorrect,
      row['correct_answer']! as String,
    ]..shuffle(_random);

    return Question.fromMap({
      ...row,
      'category': category?['name'] ?? '',
      'options': jsonEncode(options),
    });
  }

  List<String> _ids(List<Map<String, Object?>> rows) {
    return [for (final Map<String, Object?> row in rows) row['id']! as String];
  }

  int _now() => _clock().millisecondsSinceEpoch;
}
