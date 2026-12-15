import 'dart:collection';
import 'dart:math';

import '../../data/models/match_answer_record.dart';
import '../../data/models/question_model.dart';
import '../errors/game_state_exception.dart';
import 'game_state.dart';
import 'score_calculator.dart';

/// Pure Dart game state machine and session rules engine for Quizrena.
///
/// Completely decoupled from Flutter UI widgets so every rule, state
/// transition, lifeline, and score calculation can be tested deterministically.
class GameEngine {
  GameEngine({this._scoreCalculator = const ScoreCalculator(), Random? random})
    : _random = random ?? Random();

  /// Default countdown duration per question in seconds.
  static const int defaultSecondsPerQuestion = 15;

  final ScoreCalculator _scoreCalculator;
  final Random _random;

  GameState _state = GameState.setup;
  List<Question> _questions = const <Question>[];
  int _secondsPerQuestion = defaultSecondsPerQuestion;
  int _currentIndex = 0;
  int _playerCount = 1;
  int _activePlayerIndex = 0;
  List<String> _playerNames = <String>['Player 1'];
  List<int> _playerScores = <int>[0];
  List<int> _playerStreaks = <int>[0];
  List<int> _playerMaxStreaks = <int>[0];
  List<int> _playerCorrectCounts = <int>[0];
  List<bool> _fiftyFiftyAvailable = <bool>[true];
  List<bool> _skipAvailable = <bool>[true];
  bool _fiftyFiftyUsedOnCurrentQuestion = false;
  Set<String> _eliminatedOptions = <String>{};
  final List<MatchAnswerRecord> _answerRecords = <MatchAnswerRecord>[];

  /// Current lifecycle state (`setup`, `playing`, or `finished`).
  GameState get state => _state;

  /// Unmodifiable list of questions loaded for this session.
  List<Question> get questions => UnmodifiableListView<Question>(_questions);

  /// Configured time limit per question in seconds.
  int get secondsPerQuestion => _secondsPerQuestion;

  /// Zero-based index of the active question while in [GameState.playing].
  int get currentIndex => _currentIndex;

  /// Active question while in [GameState.playing], or `null` otherwise.
  Question? get currentQuestion =>
      _state == GameState.playing ? _questions[_currentIndex] : null;

  /// Currently visible options for [currentQuestion] in their original
  /// pre-shuffled order, excluding any options removed by 50/50.
  ///
  /// Empty when the game is not in [GameState.playing].
  List<String> get visibleOptions {
    final Question? active = currentQuestion;
    if (active == null) {
      return const <String>[];
    }
    return List<String>.unmodifiable(
      active.options.where(
        (String option) => !_eliminatedOptions.contains(option),
      ),
    );
  }

  /// Options removed on the active question by the 50/50 lifeline.
  Set<String> get eliminatedOptions =>
      UnmodifiableSetView<String>(_eliminatedOptions);

  /// Cumulative score earned so far by the active player.
  int get score => _playerScores[_activePlayerIndex];

  /// Current consecutive correct answer streak for the active player.
  int get currentStreak => _playerStreaks[_activePlayerIndex];

  /// Highest streak reached during this session by the active player.
  int get maxStreak => _playerMaxStreaks[_activePlayerIndex];

  /// Number of questions answered correctly so far across the session.
  int get correctCount =>
      _answerRecords.where((MatchAnswerRecord r) => r.isCorrect).length;

  /// Number of players in this session (`1` for solo, `2`..`4` for
  /// pass-and-play).
  int get playerCount => _playerCount;

  /// Zero-based seat index of the currently active player.
  int get activePlayerIndex => _activePlayerIndex;

  /// Ordered display names of all players in seat order.
  List<String> get playerNames => UnmodifiableListView<String>(_playerNames);

  /// Display name of the currently active player.
  String get activePlayerName => _playerNames[_activePlayerIndex];

  /// Cumulative score earned by [playerIndex].
  int scoreFor(int playerIndex) {
    RangeError.checkValidIndex(playerIndex, _playerScores, 'playerIndex');
    return _playerScores[playerIndex];
  }

  /// Current consecutive correct streak for [playerIndex].
  int currentStreakFor(int playerIndex) {
    RangeError.checkValidIndex(playerIndex, _playerStreaks, 'playerIndex');
    return _playerStreaks[playerIndex];
  }

  /// Highest streak achieved by [playerIndex].
  int maxStreakFor(int playerIndex) {
    RangeError.checkValidIndex(playerIndex, _playerMaxStreaks, 'playerIndex');
    return _playerMaxStreaks[playerIndex];
  }

  /// Number of questions answered correctly by [playerIndex].
  int correctCountFor(int playerIndex) {
    RangeError.checkValidIndex(
      playerIndex,
      _playerCorrectCounts,
      'playerIndex',
    );
    return _playerCorrectCounts[playerIndex];
  }

  /// Players ranked descending by score, preserving seat order on ties.
  List<({String name, int score})> get playerStandings {
    final List<int> seats = List<int>.generate(_playerCount, (int i) => i)
      ..sort((int a, int b) {
        final int cmp = _playerScores[b].compareTo(_playerScores[a]);
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    return List<({String name, int score})>.unmodifiable(
      <({String name, int score})>[
        for (final int seat in seats)
          (name: _playerNames[seat], score: _playerScores[seat]),
      ],
    );
  }

  /// Whether the once-per-game 50/50 lifeline is still available for the
  /// active player.
  bool get isFiftyFiftyAvailable => _fiftyFiftyAvailable[_activePlayerIndex];

  /// Whether the once-per-game Skip lifeline is still available for the active
  /// player.
  bool get isSkipAvailable => _skipAvailable[_activePlayerIndex];

  /// Whether the active player has already used 50/50 in this game.
  bool get hasUsedFiftyFifty => !isFiftyFiftyAvailable;

  /// Whether the active player has already used Skip in this game.
  bool get hasUsedSkip => !isSkipAvailable;

  /// Whether the 50/50 lifeline is still available for [playerIndex].
  bool isFiftyFiftyAvailableFor(int playerIndex) {
    RangeError.checkValidIndex(
      playerIndex,
      _fiftyFiftyAvailable,
      'playerIndex',
    );
    return _fiftyFiftyAvailable[playerIndex];
  }

  /// Whether the Skip lifeline is still available for [playerIndex].
  bool isSkipAvailableFor(int playerIndex) {
    RangeError.checkValidIndex(playerIndex, _skipAvailable, 'playerIndex');
    return _skipAvailable[playerIndex];
  }

  /// Serializes lifeline usage flags for [playerIndex] (defaults to
  /// [activePlayerIndex]) matching the `match_participants` columns in
  /// `docs/schema.sql`.
  Map<String, Object?> participantLifelinesDbMap([int? playerIndex]) {
    final int seat = playerIndex ?? _activePlayerIndex;
    RangeError.checkValidIndex(seat, _fiftyFiftyAvailable, 'playerIndex');
    return <String, Object?>{
      'used_fifty_fifty': _fiftyFiftyAvailable[seat] ? 0 : 1,
      'used_skip': _skipAvailable[seat] ? 0 : 1,
    };
  }

  /// Switches the active player seat (`0 <= playerIndex < playerCount`) while
  /// playing (e.g. between Pass & Play turns) so each player tracks lifelines
  /// independently.
  void setActivePlayer(int playerIndex) {
    _requirePlaying('setActivePlayer');
    RangeError.checkValidIndex(
      playerIndex,
      _fiftyFiftyAvailable,
      'playerIndex',
    );
    _activePlayerIndex = playerIndex;
  }

  /// Ordered, unmodifiable history of evaluated questions in this session.
  List<MatchAnswerRecord> get answerRecords =>
      UnmodifiableListView<MatchAnswerRecord>(_answerRecords);

  /// Sum of elapsed seconds across all recorded questions.
  int get totalTimeTaken => _answerRecords.fold<int>(
    0,
    (int total, MatchAnswerRecord r) => total + r.timeTakenSeconds,
  );

  /// Transitions `setup -> playing` with a non-empty list of [questions].
  ///
  /// Throws [GameStateException] if not in [GameState.setup].
  /// Throws [ArgumentError] if [questions] is empty or [secondsPerQuestion] is
  /// not positive. State is never mutated on error.
  void start({
    required List<Question> questions,
    int secondsPerQuestion = defaultSecondsPerQuestion,
    int? playerCount,
    List<String>? playerNames,
  }) {
    if (!_state.canTransitionTo(GameState.playing)) {
      throw GameStateException(
        currentState: _state,
        attemptedState: GameState.playing,
        action: 'start',
        message: 'Cannot start a game from state ${_state.name}.',
      );
    }
    if (questions.isEmpty) {
      throw ArgumentError.value(
        questions,
        'questions',
        'Cannot start a game with an empty question list.',
      );
    }
    if (secondsPerQuestion <= 0) {
      throw ArgumentError.value(
        secondsPerQuestion,
        'secondsPerQuestion',
        'Seconds per question must be greater than zero.',
      );
    }

    final List<String> resolvedNames;
    final int resolvedCount;
    if (playerNames != null) {
      if (playerNames.isEmpty) {
        throw ArgumentError.value(
          playerNames,
          'playerNames',
          'Player names list cannot be empty.',
        );
      }
      final Set<String> seen = <String>{};
      resolvedNames = <String>[];
      for (final String raw in playerNames) {
        final String trimmed = raw.trim();
        if (trimmed.isEmpty) {
          throw ArgumentError.value(
            playerNames,
            'playerNames',
            'Player names cannot be blank.',
          );
        }
        final String key = trimmed.toLowerCase();
        if (!seen.add(key)) {
          throw ArgumentError.value(
            playerNames,
            'playerNames',
            'Player names must be unique.',
          );
        }
        resolvedNames.add(trimmed);
      }
      resolvedCount = resolvedNames.length;
      if (playerCount != null && playerCount != resolvedCount) {
        throw ArgumentError.value(
          playerCount,
          'playerCount',
          'playerCount ($playerCount) does not match playerNames length ($resolvedCount).',
        );
      }
    } else {
      resolvedCount = playerCount ?? 1;
      if (resolvedCount < 1) {
        throw ArgumentError.value(
          resolvedCount,
          'playerCount',
          'Player count must be at least 1.',
        );
      }
      resolvedNames = List<String>.generate(
        resolvedCount,
        (int i) => 'Player ${i + 1}',
      );
    }

    _questions = List<Question>.unmodifiable(questions);
    _secondsPerQuestion = secondsPerQuestion;
    _currentIndex = 0;
    _playerCount = resolvedCount;
    _activePlayerIndex = 0;
    _playerNames = List<String>.unmodifiable(resolvedNames);
    _playerScores = List<int>.filled(resolvedCount, 0);
    _playerStreaks = List<int>.filled(resolvedCount, 0);
    _playerMaxStreaks = List<int>.filled(resolvedCount, 0);
    _playerCorrectCounts = List<int>.filled(resolvedCount, 0);
    _fiftyFiftyAvailable = List<bool>.filled(resolvedCount, true);
    _skipAvailable = List<bool>.filled(resolvedCount, true);
    _fiftyFiftyUsedOnCurrentQuestion = false;
    _eliminatedOptions = <String>{};
    _answerRecords.clear();
    _state = GameState.playing;
  }

  /// Validates and performs an explicit state transition.
  ///
  /// Only `playing -> finished` can be triggered directly via [transitionTo];
  /// `setup -> playing` must supply questions via [start]. All invalid
  /// transitions throw [GameStateException] without mutating state.
  void transitionTo(GameState next) {
    if (!_state.canTransitionTo(next)) {
      throw GameStateException(
        currentState: _state,
        attemptedState: next,
        action: 'transitionTo',
        message:
            'Invalid game state transition from ${_state.name} to ${next.name}.',
      );
    }
    if (next == GameState.playing) {
      throw GameStateException(
        currentState: _state,
        attemptedState: next,
        action: 'transitionTo',
        message:
            'Use start(questions: ...) to transition from setup to playing.',
      );
    }
    endGame();
  }

  /// Explicitly transitions `playing -> finished`.
  ///
  /// Throws [GameStateException] if not in [GameState.playing].
  void endGame() {
    if (!_state.canTransitionTo(GameState.finished)) {
      throw GameStateException(
        currentState: _state,
        attemptedState: GameState.finished,
        action: 'endGame',
        message: 'Cannot end a game from state ${_state.name}.',
      );
    }
    _eliminatedOptions = <String>{};
    _fiftyFiftyUsedOnCurrentQuestion = false;
    _state = GameState.finished;
  }

  /// Evaluates [chosenOption] for the active question given [remainingSeconds].
  ///
  /// Updates score, streak, and [answerRecords], then advances to the next
  /// question (or transitions to [GameState.finished] after the last question).
  ///
  /// Throws [GameStateException] if not in [GameState.playing] or if
  /// [chosenOption] was eliminated by the 50/50 lifeline.
  /// Throws [ArgumentError] if [chosenOption] is not one of the current
  /// question's options.
  MatchAnswerRecord submitAnswer(
    String chosenOption, {
    required int remainingSeconds,
  }) {
    _requirePlaying('submitAnswer');
    final Question question = _questions[_currentIndex];

    if (_eliminatedOptions.contains(chosenOption)) {
      throw GameStateException(
        currentState: _state,
        action: 'submitAnswer',
        message: 'Cannot submit option "$chosenOption" eliminated by 50/50.',
      );
    }
    if (!question.options.contains(chosenOption)) {
      throw ArgumentError.value(
        chosenOption,
        'chosenOption',
        'Chosen option is not one of the current question options.',
      );
    }

    final int clampedRemaining = remainingSeconds.clamp(0, _secondsPerQuestion);
    final int timeTaken = (_secondsPerQuestion - clampedRemaining).clamp(
      0,
      _secondsPerQuestion,
    );
    final bool isCorrect = chosenOption == question.correctAnswer;

    final ScoreBreakdown breakdown = _scoreCalculator.calculate(
      isCorrect: isCorrect,
      remainingSeconds: clampedRemaining,
      totalQuestionSeconds: _secondsPerQuestion,
      currentStreak: _playerStreaks[_activePlayerIndex],
    );

    _playerScores[_activePlayerIndex] += breakdown.totalPoints;
    _playerStreaks[_activePlayerIndex] = breakdown.newStreak;
    if (breakdown.newStreak > _playerMaxStreaks[_activePlayerIndex]) {
      _playerMaxStreaks[_activePlayerIndex] = breakdown.newStreak;
    }
    if (isCorrect) {
      _playerCorrectCounts[_activePlayerIndex]++;
    }

    final MatchAnswerRecord record = MatchAnswerRecord(
      questionId: question.id,
      question: question,
      questionNumber: _currentIndex + 1,
      chosenAnswer: chosenOption,
      isCorrect: isCorrect,
      timeTakenSeconds: timeTaken,
      pointsEarned: breakdown.totalPoints,
      wasSkipped: false,
      usedFiftyFifty: _fiftyFiftyUsedOnCurrentQuestion,
    );
    _answerRecords.add(record);
    _advanceOrFinish();
    return record;
  }

  /// Records a timeout on the active question (`0` points, streak reset to `0`,
  /// `chosenAnswer = null`, `wasSkipped = false`) and advances or finishes.
  ///
  /// Throws [GameStateException] if not in [GameState.playing].
  MatchAnswerRecord handleTimeout() {
    _requirePlaying('handleTimeout');
    final Question question = _questions[_currentIndex];

    _playerStreaks[_activePlayerIndex] = 0;
    final MatchAnswerRecord record = MatchAnswerRecord(
      questionId: question.id,
      question: question,
      questionNumber: _currentIndex + 1,
      chosenAnswer: null,
      isCorrect: false,
      timeTakenSeconds: _secondsPerQuestion,
      pointsEarned: ScoreCalculator.incorrectPoints,
      wasSkipped: false,
      usedFiftyFifty: _fiftyFiftyUsedOnCurrentQuestion,
    );
    _answerRecords.add(record);
    _advanceOrFinish();
    return record;
  }

  /// Uses the once-per-game 50/50 lifeline on the current question, removing
  /// two wrong options so the correct answer and one wrong option remain
  /// visible.
  ///
  /// Returns the updated [visibleOptions].
  /// Throws [GameStateException] if not in [GameState.playing], if 50/50 was
  /// already used, or if the current question has fewer than two wrong options.
  List<String> useFiftyFifty() {
    _requirePlaying('useFiftyFifty');
    if (!isFiftyFiftyAvailable) {
      throw GameStateException(
        currentState: _state,
        action: 'useFiftyFifty',
        message: 'The 50/50 lifeline has already been used in this game.',
      );
    }

    final Question question = _questions[_currentIndex];
    final List<String> wrongOptions = question.options
        .where((String option) => option != question.correctAnswer)
        .toList();

    if (wrongOptions.length < 2) {
      throw GameStateException(
        currentState: _state,
        action: 'useFiftyFifty',
        message: 'The 50/50 lifeline requires at least two wrong options on the current question.',
      );
    }

    wrongOptions.shuffle(_random);
    _eliminatedOptions = wrongOptions.take(2).toSet();
    _fiftyFiftyAvailable[_activePlayerIndex] = false;
    _fiftyFiftyUsedOnCurrentQuestion = true;
    return visibleOptions;
  }

  /// Uses the once-per-game Skip lifeline on the current question.
  ///
  /// Records the question as skipped (`chosenAnswer = null`, `wasSkipped = true`,
  /// `0` points), resets [currentStreak] to `0`, and advances to the next
  /// question (or transitions to [GameState.finished] if on the last question).
  ///
  /// Throws [GameStateException] if not in [GameState.playing] or if Skip was
  /// already used.
  MatchAnswerRecord skipQuestion({int? remainingSeconds}) {
    _requirePlaying('skipQuestion');
    if (!isSkipAvailable) {
      throw GameStateException(
        currentState: _state,
        action: 'skipQuestion',
        message: 'The Skip lifeline has already been used in this game.',
      );
    }

    final Question question = _questions[_currentIndex];
    final int clampedRemaining = (remainingSeconds ?? _secondsPerQuestion)
        .clamp(0, _secondsPerQuestion);
    final int timeTaken = (_secondsPerQuestion - clampedRemaining).clamp(
      0,
      _secondsPerQuestion,
    );

    _skipAvailable[_activePlayerIndex] = false;
    _playerStreaks[_activePlayerIndex] = 0;

    final MatchAnswerRecord record = MatchAnswerRecord(
      questionId: question.id,
      question: question,
      questionNumber: _currentIndex + 1,
      chosenAnswer: null,
      isCorrect: false,
      timeTakenSeconds: timeTaken,
      pointsEarned: ScoreCalculator.incorrectPoints,
      wasSkipped: true,
      usedFiftyFifty: _fiftyFiftyUsedOnCurrentQuestion,
    );
    _answerRecords.add(record);
    _advanceOrFinish();
    return record;
  }

  void _requirePlaying(String action) {
    if (_state != GameState.playing) {
      throw GameStateException(
        currentState: _state,
        action: action,
        message:
            'Action "$action" is only valid while playing '
            '(current state: ${_state.name}).',
      );
    }
  }

  void _advanceOrFinish() {
    _eliminatedOptions = <String>{};
    _fiftyFiftyUsedOnCurrentQuestion = false;
    if (_currentIndex + 1 < _questions.length) {
      _currentIndex++;
      if (_playerCount > 1) {
        _activePlayerIndex = (_activePlayerIndex + 1) % _playerCount;
      }
    } else {
      _state = GameState.finished;
    }
  }
}
