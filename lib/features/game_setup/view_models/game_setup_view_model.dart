import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:quizrena/core/errors/trivia_exception.dart';
import 'package:quizrena/data/models/category_model.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/repositories/trivia_repository.dart';
import 'package:quizrena/features/game_setup/data/sample_categories.dart';
import 'package:quizrena/features/game_setup/models/difficulty.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/models/game_setup_config.dart';
import 'package:quizrena/features/game_setup/models/trivia_category.dart';

class PlayerEntry {
  PlayerEntry(this.id, [this.name = '']);

  final int id;
  String name;
}

class GameSetupViewModel extends ChangeNotifier {
  GameSetupViewModel({
    required this.mode,
    this.repository,
    List<TriviaCategory> categories = sampleCategories,
  }) : _categories = categories,
       _category = categories.first {
    for (var i = 0; i < minPlayers; i++) {
      _players.add(PlayerEntry(_nextId++));
    }
  }

  static const int minPlayers = 2;
  static const int maxPlayers = 4;
  static const int minQuestions = 5;
  static const int maxQuestions = 50;

  final GameMode mode;
  final TriviaRepository? repository;

  List<TriviaCategory> _categories;
  bool _loading = false;
  String? _error;

  final List<PlayerEntry> _players = [];
  int _nextId = 0;
  TriviaCategory _category;
  Difficulty _difficulty = Difficulty.medium;
  int _questionCount = 10;
  bool _submitted = false;

  bool get isPassAndPlay => mode == GameMode.passAndPlay;
  List<TriviaCategory> get categories => _categories;
  bool get isLoading => _loading;
  bool get isOffline => repository?.isOffline ?? false;
  String? get error => _error;
  TriviaCategory get category => _category;
  Difficulty get difficulty => _difficulty;
  int get questionCount => _questionCount;
  UnmodifiableListView<PlayerEntry> get players =>
      UnmodifiableListView(_players);
  bool get canAddPlayer => _players.length < maxPlayers;
  bool get canRemovePlayer => _players.length > minPlayers;

  /// Replaces the sample list with the API categories, or the cached ones
  /// when offline. The sample list stays if neither is available.
  Future<void> loadCategories() async {
    if (repository == null) return;
    try {
      final List<Category> loaded = await repository!.getCategories();
      _categories = [sampleCategories.first, ...loaded.map(_withIcon)];
      _category = _categories.firstWhere(
        (c) => c.id == _category.id,
        orElse: () => _categories.first,
      );
    } on NoCategoriesException catch (e) {
      _error = e.message;
    }
    notifyListeners();
  }

  TriviaCategory _withIcon(Category category) {
    final IconData icon = sampleCategories
        .firstWhere(
          (c) => c.id == category.id,
          orElse: () => const TriviaCategory(
            id: null,
            name: '',
            icon: Icons.category_outlined,
          ),
        )
        .icon;
    return TriviaCategory(id: category.id, name: category.name, icon: icon);
  }

  /// Questions for [config], or null with [error] set when none can be
  /// loaded.
  Future<List<Question>?> loadQuestions(GameSetupConfig config) async {
    if (repository == null) return null;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      return await repository!.getQuestions(
        amount: config.questionCount,
        categoryId: config.category.id,
        difficulty: config.difficulty.apiValue,
      );
    } on NotEnoughQuestionsException catch (e) {
      _error = e.message;
      return null;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void selectCategory(TriviaCategory value) {
    _category = value;
    notifyListeners();
  }

  void selectDifficulty(Difficulty value) {
    _difficulty = value;
    notifyListeners();
  }

  void setQuestionCount(int value) {
    _questionCount = value.clamp(minQuestions, maxQuestions);
    notifyListeners();
  }

  void addPlayer() {
    if (!canAddPlayer) return;
    _players.add(PlayerEntry(_nextId++));
    notifyListeners();
  }

  void removePlayer(int id) {
    if (!canRemovePlayer) return;
    _players.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  void updatePlayerName(int id, String value) {
    _players.firstWhere((p) => p.id == id).name = value;
    notifyListeners();
  }

  String? playerError(int id) {
    final entry = _players.firstWhere((p) => p.id == id);
    final name = entry.name.trim();
    if (name.isEmpty) return _submitted ? 'Enter a name' : null;
    final duplicate = _players.any(
      (p) => p.id != id && p.name.trim().toLowerCase() == name.toLowerCase(),
    );
    return duplicate ? 'Names must be unique' : null;
  }

  bool get isValid {
    if (!isPassAndPlay) return true;
    return _players.every(
      (p) => p.name.trim().isNotEmpty && playerError(p.id) == null,
    );
  }

  GameSetupConfig? start() {
    _submitted = true;
    notifyListeners();
    if (!isValid) return null;
    return GameSetupConfig(
      mode: mode,
      category: _category,
      difficulty: _difficulty,
      questionCount: _questionCount,
      playerNames: isPassAndPlay
          ? _players.map((p) => p.name.trim()).toList()
          : const [],
    );
  }
}
