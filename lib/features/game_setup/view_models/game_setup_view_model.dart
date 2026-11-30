import 'dart:collection';

import 'package:flutter/foundation.dart';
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
    this.categories = sampleCategories,
  }) : _category = categories.first {
    for (var i = 0; i < minPlayers; i++) {
      _players.add(PlayerEntry(_nextId++));
    }
  }

  static const int minPlayers = 2;
  static const int maxPlayers = 4;
  static const int minQuestions = 5;
  static const int maxQuestions = 50;

  final GameMode mode;
  final List<TriviaCategory> categories;

  final List<PlayerEntry> _players = [];
  int _nextId = 0;
  TriviaCategory _category;
  Difficulty _difficulty = Difficulty.medium;
  int _questionCount = 10;
  bool _submitted = false;

  bool get isPassAndPlay => mode == GameMode.passAndPlay;
  TriviaCategory get category => _category;
  Difficulty get difficulty => _difficulty;
  int get questionCount => _questionCount;
  UnmodifiableListView<PlayerEntry> get players =>
      UnmodifiableListView(_players);
  bool get canAddPlayer => _players.length < maxPlayers;
  bool get canRemovePlayer => _players.length > minPlayers;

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