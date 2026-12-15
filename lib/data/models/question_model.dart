import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

/// Arabic text of a [Question]. [options] follow the order of
/// [Question.options].
typedef QuestionTranslation = ({String question, List<String> options});

/// A trivia question from the Open Trivia Database.
///
/// Questions are requested with `encode=base64`
/// (`https://opentdb.com/api.php?amount=...&encode=base64`), so every field
/// arrives Base64-encoded and is decoded once in [Question.fromJson].
///
/// Mirrors the SQLite `cached_questions` table:
/// `id TEXT PRIMARY KEY, category TEXT, type TEXT, difficulty TEXT,
/// question TEXT, correct_answer TEXT, incorrect_answers TEXT, options TEXT`
/// — `incorrect_answers` and `options` are stored as JSON strings so the
/// shuffled [options] order survives an offline round-trip.
@immutable
class Question {
  Question._({
    required this.id,
    required this.category,
    required this.type,
    required this.difficulty,
    required this.question,
    required this.correctAnswer,
    required List<String> incorrectAnswers,
    required List<String> options,
    this.translation,
  }) : incorrectAnswers = List<String>.unmodifiable(incorrectAnswers),
       options = List<String>.unmodifiable(options);

  /// Stable identity key used by the `cached_questions` table to
  /// deduplicate rows (INSERT OR REPLACE) across sessions and devices.
  final String id;

  /// Decoded category name, e.g. `General Knowledge`.
  final String category;

  /// Decoded question type: `multiple` or `boolean`.
  final String type;

  /// Decoded difficulty: `easy`, `medium` or `hard`.
  final String difficulty;

  /// Decoded question text.
  final String question;

  /// Decoded correct answer.
  final String correctAnswer;

  /// Decoded wrong answers (unmodifiable, in OpenTDB's original order).
  final List<String> incorrectAnswers;

  /// All options (correct + incorrect) shuffled exactly once when the
  /// [Question] was created (unmodifiable). The order is fixed for the
  /// lifetime of the object — and persisted to SQLite — so `option B`
  /// stays `option B` across screen rotations and voice commands.
  final List<String> options;

  /// Arabic text for this round, null when it is played as written. Only for
  /// display: answers are always checked against the original text.
  final QuestionTranslation? translation;

  static final RegExp _arabicLetters = RegExp(r'[\u0600-\u06FF]');

  /// Whether the question was already written in Arabic.
  bool get isWrittenInArabic => _arabicLetters.hasMatch(question);

  /// Whether the player sees this question in Arabic.
  bool get isShownInArabic => translation != null || isWrittenInArabic;

  /// Question text to show on screen.
  String get displayQuestion => translation?.question ?? question;

  /// Text to show for one of the original [options].
  String displayOption(String option) {
    final int index = options.indexOf(option);
    if (translation == null || index == -1) {
      return option;
    }
    return translation!.options[index];
  }

  /// Like [displayOption], to use inside an English sentence. The invisible
  /// isolate marks keep Arabic words and numbers in the right order.
  String inlineOption(String option) {
    return translation == null
        ? option
        : '\u2068${displayOption(option)}\u2069';
  }

  /// Copy of this question shown with [translation], or as written when null.
  Question withTranslation(QuestionTranslation? translation) {
    return Question._(
      id: id,
      category: category,
      type: type,
      difficulty: difficulty,
      question: question,
      correctAnswer: correctAnswer,
      incorrectAnswers: incorrectAnswers,
      options: options,
      translation: translation,
    );
  }

  /// Index of [correctAnswer] inside [options], or -1 if absent.
  int get correctOptionIndex => options.indexOf(correctAnswer);

  /// Builds a [Question] from one OpenTDB API item (Base64-encoded fields).
  ///
  /// Pass [random] to make the option order reproducible (tests, seeding);
  /// otherwise a fresh [Random] shuffles the options once.
  factory Question.fromJson(Map<String, dynamic> json, {Random? random}) {
    final String category = _decodeField(json['category'] as String);
    final String type = _decodeField(json['type'] as String);
    final String difficulty = _decodeField(json['difficulty'] as String);
    final String question = _decodeField(json['question'] as String);
    final String correctAnswer = _decodeField(json['correct_answer'] as String);
    final List<String> incorrectAnswers =
        (json['incorrect_answers'] as List<dynamic>)
            .map((dynamic raw) => _decodeField(raw as String))
            .toList();

    // Shuffle the combined options exactly once; this fixed order is what
    // makes "option B" stable across rebuilds, rotations and voice input.
    final List<String> options = <String>[...incorrectAnswers, correctAnswer]
      ..shuffle(random ?? Random());

    return Question._(
      id: _stableId(
        category: category,
        type: type,
        difficulty: difficulty,
        question: question,
      ),
      category: category,
      type: type,
      difficulty: difficulty,
      question: question,
      correctAnswer: correctAnswer,
      incorrectAnswers: incorrectAnswers,
      options: options,
    );
  }

  /// Row for the SQLite `cached_questions` table.
  ///
  /// Stores already-decoded strings; `incorrect_answers` and `options` are
  /// serialized as JSON so the exact [options] order is preserved offline.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'category': category,
      'type': type,
      'difficulty': difficulty,
      'question': question,
      'correct_answer': correctAnswer,
      'incorrect_answers': jsonEncode(incorrectAnswers),
      'options': jsonEncode(options),
    };
  }

  /// Rebuilds a [Question] from a SQLite `cached_questions` row.
  ///
  /// The stored [options] order is restored verbatim — no re-shuffling.
  factory Question.fromMap(Map<String, dynamic> map) {
    return Question._(
      id: map['id'] as String,
      category: map['category'] as String,
      type: map['type'] as String,
      difficulty: map['difficulty'] as String,
      question: map['question'] as String,
      correctAnswer: map['correct_answer'] as String,
      incorrectAnswers: List<String>.from(
        jsonDecode(map['incorrect_answers'] as String) as List<dynamic>,
      ),
      options: List<String>.from(
        jsonDecode(map['options'] as String) as List<dynamic>,
      ),
    );
  }

  /// Decodes an OpenTDB Base64 field with a plain-text fallback.
  ///
  /// We request `encode=base64`, but some sources (cached responses, mocks,
  /// manually crafted JSON) contain plain UTF-8; invalid Base64 (or invalid
  /// UTF-8 result) falls back to the original string.
  static String _decodeField(String raw) {
    try {
      return utf8.decode(base64.decode(raw));
    } on FormatException {
      return raw;
    }
  }

  /// FNV-1a (64-bit) over the identity fields, separated by the unit
  /// separator control character (which cannot appear in trivia text).
  ///
  /// Deterministic across app runs, devices and Dart versions — unlike
  /// `String.hashCode`, which gives no stability guarantee and therefore
  /// cannot be trusted as a persisted deduplication key.
  static String _stableId({
    required String category,
    required String type,
    required String difficulty,
    required String question,
  }) {
    const int fnvPrime = 0x00000100000001B3;
    const int fnvOffsetBasis = 0xcbf29ce484222325;
    int hash = fnvOffsetBasis;
    final List<int> bytes = utf8.encode(
      '$category\x1f$type\x1f$difficulty\x1f$question',
    );
    for (final int byte in bytes) {
      hash ^= byte;
      hash = (hash * fnvPrime) & 0x7FFFFFFFFFFFFFFF;
    }
    return hash.toRadixString(36);
  }
}
