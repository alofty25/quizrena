import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/game/game_engine.dart';
import '../core/game/game_state.dart';
import '../core/game/score_calculator.dart';
import '../data/models/match_answer_record.dart';
import '../data/models/question_model.dart';

/// Factory signature for creating periodic countdown timers.
///
/// Injectable so tests can control or inspect timer lifecycle without relying
/// on real wall-clock delays.
typedef PeriodicTimerFactory = Timer Function(
  Duration duration,
  void Function(Timer timer) callback,
);

/// ViewModel for the Question screen and Results & Review screen.
///
/// Owns the active [GameEngine] and per-question countdown timer so screen
/// rotations preserve the active question, remaining timer, score, streak,
/// lifelines, and pre-shuffled options.
class GameViewModel extends ChangeNotifier {
  GameViewModel({
    ScoreCalculator scoreCalculator = const ScoreCalculator(),
    Random? random,
    PeriodicTimerFactory? timerFactory,
    this._enableAutoTimer = true,
  }) : _scoreCalculator = scoreCalculator,
       _random = random,
       _timerFactory = timerFactory ?? Timer.periodic,
       _engine = GameEngine(scoreCalculator: scoreCalculator, random: random);

  final ScoreCalculator _scoreCalculator;
  final Random? _random;
  final PeriodicTimerFactory _timerFactory;
  final bool _enableAutoTimer;

  GameEngine _engine;
  Timer? _timer;
  int _remainingSeconds = 0;

  /// Current game lifecycle state (`setup`, `playing`, or `finished`).
  GameState get state => _engine.state;

  /// Unmodifiable list of questions for the current session.
  List<Question> get questions => _engine.questions;

  /// Zero-based index of the active question.
  int get currentIndex => _engine.currentIndex;

  /// Active question while playing, or `null` in `setup` / `finished`.
  Question? get currentQuestion => _engine.currentQuestion;

  /// Visible answer options for [currentQuestion], reflecting 50/50 if used
  /// on this question while keeping the original pre-shuffled order.
  List<String> get visibleOptions => _engine.visibleOptions;

  /// Options removed on the active question by 50/50.
  Set<String> get eliminatedOptions => _engine.eliminatedOptions;

  /// Seconds remaining on the active question countdown.
  int get remainingSeconds => _remainingSeconds;

  /// Configured duration per question in seconds.
  int get secondsPerQuestion => _engine.secondsPerQuestion;

  /// Cumulative session score.
  int get score => _engine.score;

  /// Current consecutive correct answer streak.
  int get currentStreak => _engine.currentStreak;

  /// Highest streak achieved in this session.
  int get maxStreak => _engine.maxStreak;

  /// Total correctly answered questions in this session.
  int get correctCount => _engine.correctCount;

  /// Fraction of answered questions that were correct (`0.0`..`1.0`).
  double get accuracy =>
      answerRecords.isEmpty ? 0.0 : correctCount / answerRecords.length;

  /// Whether the once-per-game 50/50 lifeline is available.
  bool get isFiftyFiftyAvailable => _engine.isFiftyFiftyAvailable;

  /// Whether the once-per-game Skip lifeline is available.
  bool get isSkipAvailable => _engine.isSkipAvailable;

  /// Ordered, unmodifiable per-question answer records for Results & Review.
  List<MatchAnswerRecord> get answerRecords => _engine.answerRecords;

  /// Sum of elapsed seconds across all recorded questions.
  int get totalTimeTaken => _engine.totalTimeTaken;

  /// Starts a new game session (`setup -> playing`) with [questions].
  ///
  /// Throws [GameStateException] if not in [GameState.setup], or
  /// [ArgumentError] if [questions] is empty or [secondsPerQuestion] `<= 0`.
  void startGame({
    required List<Question> questions,
    int secondsPerQuestion = GameEngine.defaultSecondsPerQuestion,
  }) {
    _engine.start(questions: questions, secondsPerQuestion: secondsPerQuestion);
    _remainingSeconds = _engine.secondsPerQuestion;
    _startTimerIfEnabled();
    notifyListeners();
  }

  /// Advances the countdown by one second.
  ///
  /// When [remainingSeconds] reaches `0`, automatically submits a timeout
  /// (`0` points, streak reset to `0`) and moves to the next question or
  /// finishes the game.
  void tickTimer() {
    if (_engine.state != GameState.playing) {
      return;
    }

    if (_remainingSeconds > 1) {
      _remainingSeconds--;
      notifyListeners();
      return;
    }

    _remainingSeconds = 0;
    _engine.handleTimeout();
    _syncTimerAfterQuestionEnd();
    notifyListeners();
  }

  /// Submits [chosenOption] for the active question at the current
  /// [remainingSeconds].
  void submitAnswer(String chosenOption) {
    _engine.submitAnswer(chosenOption, remainingSeconds: _remainingSeconds);
    _syncTimerAfterQuestionEnd();
    notifyListeners();
  }

  /// Activates the once-per-game 50/50 lifeline on the active question.
  void useFiftyFifty() {
    _engine.useFiftyFifty();
    notifyListeners();
  }

  /// Activates the once-per-game Skip lifeline on the active question.
  void skipQuestion() {
    _engine.skipQuestion(remainingSeconds: _remainingSeconds);
    _syncTimerAfterQuestionEnd();
    notifyListeners();
  }

  /// Explicitly ends an active session (`playing -> finished`).
  void endGame() {
    _engine.endGame();
    _cancelTimer();
    _remainingSeconds = 0;
    notifyListeners();
  }

  /// Cancels any active timer and returns cleanly to [GameState.setup] with a
  /// fresh [GameEngine] for a new match.
  void reset() {
    _cancelTimer();
    _engine = GameEngine(scoreCalculator: _scoreCalculator, random: _random);
    _remainingSeconds = 0;
    notifyListeners();
  }

  void _syncTimerAfterQuestionEnd() {
    if (_engine.state == GameState.playing) {
      _remainingSeconds = _engine.secondsPerQuestion;
      _startTimerIfEnabled();
    } else {
      _cancelTimer();
      _remainingSeconds = 0;
    }
  }

  void _startTimerIfEnabled() {
    _cancelTimer();
    if (!_enableAutoTimer) {
      return;
    }
    _timer = _timerFactory(
      const Duration(seconds: 1),
      (Timer _) => tickTimer(),
    );
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _cancelTimer();
    super.dispose();
  }
}
