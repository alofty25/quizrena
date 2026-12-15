import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/errors/game_state_exception.dart';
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

/// Clock signature returning the current timestamp.
///
/// Injectable so tests can advance time deterministically without sleeps.
typedef Clock = DateTime Function();

/// ViewModel for the Question screen and Results & Review screen.
///
/// Owns the active [GameEngine], transient per-question selection state, and a
/// timestamp-anchored countdown timer so screen rotations preserve the active
/// question, exact remaining time, score, streak, selected answer, lifelines,
/// and pre-shuffled options.
class GameViewModel extends ChangeNotifier {
  GameViewModel({
    ScoreCalculator scoreCalculator = const ScoreCalculator(),
    Random? random,
    PeriodicTimerFactory? timerFactory,
    Clock? clock,
    this._tickInterval = defaultTickInterval,
    this._enableAutoTimer = true,
  }) : _scoreCalculator = scoreCalculator,
       _random = random,
       _timerFactory = timerFactory ?? Timer.periodic,
       _clock = clock ?? DateTime.now,
       _engine = GameEngine(scoreCalculator: scoreCalculator, random: random);

  /// Default periodic ticker cadence used to refresh countdown UI and detect
  /// expiry promptly without drifting.
  static const Duration defaultTickInterval = Duration(milliseconds: 250);

  final ScoreCalculator _scoreCalculator;
  final Random? _random;
  final PeriodicTimerFactory _timerFactory;
  final Clock _clock;
  final Duration _tickInterval;
  final bool _enableAutoTimer;

  GameEngine _engine;
  Timer? _timer;
  DateTime? _questionStartedAt;
  Duration _elapsedBeforePause = Duration.zero;
  bool _isPaused = false;
  String? _selectedOption;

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

  /// Transient option currently highlighted/selected on the active question
  /// (before or during answer feedback). Cleared when advancing to the next
  /// question or ending/resetting the session.
  String? get selectedOption => _selectedOption;

  /// Whether the active question's countdown is currently paused (e.g., while
  /// the app is backgrounded).
  bool get isPaused => _isPaused;

  /// Configured duration per question in seconds.
  int get secondsPerQuestion => _engine.secondsPerQuestion;

  /// Configured duration per question as a [Duration].
  Duration get totalQuestionDuration =>
      Duration(seconds: _engine.secondsPerQuestion);

  /// Active elapsed duration on the current question, excluding paused time,
  /// clamped to `[Duration.zero, totalQuestionDuration]`.
  Duration get elapsedDuration {
    if (_engine.state != GameState.playing) {
      return Duration.zero;
    }
    Duration elapsed = _elapsedBeforePause;
    if (!_isPaused && _questionStartedAt != null) {
      final Duration sinceStart = _clock().difference(_questionStartedAt!);
      if (sinceStart > Duration.zero) {
        elapsed += sinceStart;
      }
    }
    if (elapsed > totalQuestionDuration) {
      return totalQuestionDuration;
    }
    return elapsed;
  }

  /// Remaining duration on the current question computed dynamically from
  /// `(totalQuestionDuration - elapsedDuration)`.
  Duration get remainingDuration {
    if (_engine.state != GameState.playing) {
      return Duration.zero;
    }
    final Duration remaining = totalQuestionDuration - elapsedDuration;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  /// Whole seconds remaining on the active question countdown (rounded up so
  /// `0` is only reported once the timer has actually expired).
  int get remainingSeconds {
    final int remainingMs = remainingDuration.inMilliseconds;
    if (remainingMs <= 0) {
      return 0;
    }
    return (remainingMs / Duration.millisecondsPerSecond).ceil();
  }

  /// Normalized remaining countdown progress in `[0.0, 1.0]`.
  double get remainingProgress {
    final int totalMs = totalQuestionDuration.inMilliseconds;
    if (_engine.state != GameState.playing || totalMs <= 0) {
      return 0.0;
    }
    return (remainingDuration.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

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

  /// Number of players in this session (`1` for solo, `2`..`4` for
  /// pass-and-play).
  int get playerCount => _engine.playerCount;

  /// Zero-based seat index of the currently active player.
  int get activePlayerIndex => _engine.activePlayerIndex;

  /// Ordered display names of all players in seat order.
  List<String> get playerNames => _engine.playerNames;

  /// Display name of the currently active player.
  String get activePlayerName => _engine.activePlayerName;

  /// Cumulative score earned by [playerIndex].
  int scoreFor(int playerIndex) => _engine.scoreFor(playerIndex);

  /// Current consecutive correct streak for [playerIndex].
  int currentStreakFor(int playerIndex) =>
      _engine.currentStreakFor(playerIndex);

  /// Highest streak achieved by [playerIndex].
  int maxStreakFor(int playerIndex) => _engine.maxStreakFor(playerIndex);

  /// Number of questions answered correctly by [playerIndex].
  int correctCountFor(int playerIndex) => _engine.correctCountFor(playerIndex);

  /// Players ranked descending by score, preserving seat order on ties.
  List<({String name, int score})> get playerStandings =>
      _engine.playerStandings;

  /// Whether the once-per-game 50/50 lifeline is available for the active
  /// player.
  bool get isFiftyFiftyAvailable => _engine.isFiftyFiftyAvailable;

  /// Whether the once-per-game Skip lifeline is available for the active
  /// player.
  bool get isSkipAvailable => _engine.isSkipAvailable;

  /// Whether the active player has already used 50/50 in this game.
  bool get hasUsedFiftyFifty => _engine.hasUsedFiftyFifty;

  /// Whether the active player has already used Skip in this game.
  bool get hasUsedSkip => _engine.hasUsedSkip;

  /// Whether the 50/50 lifeline is available for [playerIndex].
  bool isFiftyFiftyAvailableFor(int playerIndex) =>
      _engine.isFiftyFiftyAvailableFor(playerIndex);

  /// Whether the Skip lifeline is available for [playerIndex].
  bool isSkipAvailableFor(int playerIndex) =>
      _engine.isSkipAvailableFor(playerIndex);

  /// Serializes lifeline usage flags for [playerIndex] matching
  /// `match_participants.used_fifty_fifty` and `used_skip`.
  Map<String, Object?> participantLifelinesDbMap([int? playerIndex]) =>
      _engine.participantLifelinesDbMap(playerIndex);

  /// Switches the active player seat while playing (Pass & Play).
  void setActivePlayer(int playerIndex) {
    _engine.setActivePlayer(playerIndex);
    notifyListeners();
  }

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
    int? playerCount,
    List<String>? playerNames,
  }) {
    _engine.start(
      questions: questions,
      secondsPerQuestion: secondsPerQuestion,
      playerCount: playerCount,
      playerNames: playerNames,
    );
    _selectedOption = null;
    _resetQuestionClock();
    _startTimerIfEnabled();
    notifyListeners();
  }

  /// Highlights [option] as the active question's transient selection so
  /// rotation preserves the highlighted choice before/during feedback.
  ///
  /// Throws [GameStateException] if not playing or if [option] was eliminated
  /// by 50/50. Throws [ArgumentError] if [option] is not a valid option on the
  /// current question.
  void selectOption(String option) {
    if (_engine.state != GameState.playing) {
      throw GameStateException(
        currentState: _engine.state,
        action: 'selectOption',
        message:
            'Action "selectOption" is only valid while playing '
            '(current state: ${_engine.state.name}).',
      );
    }
    if (_engine.eliminatedOptions.contains(option)) {
      throw GameStateException(
        currentState: _engine.state,
        action: 'selectOption',
        message: 'Cannot select option "$option" eliminated by 50/50.',
      );
    }
    if (!_engine.currentQuestion!.options.contains(option)) {
      throw ArgumentError.value(
        option,
        'option',
        'Selected option is not one of the current question options.',
      );
    }
    if (_selectedOption == option) {
      return;
    }
    _selectedOption = option;
    notifyListeners();
  }

  /// Clears any transient [selectedOption] on the active question.
  void clearSelectedOption() {
    if (_selectedOption == null) {
      return;
    }
    _selectedOption = null;
    notifyListeners();
  }

  /// Evaluates the current timestamp against the active question's deadline.
  ///
  /// When remaining time reaches `0`, cancels the periodic ticker immediately,
  /// records the question as timed out (`0` points, streak reset to `0`), and
  /// advances to the next question or finishes the game.
  void tickTimer() {
    if (_engine.state != GameState.playing || _isPaused) {
      return;
    }

    if (remainingDuration <= Duration.zero) {
      _handleTimeout();
      return;
    }

    notifyListeners();
  }

  /// Pauses the active question's countdown (e.g., when the app moves to the
  /// background), preserving the exact active elapsed duration up to `clock()`.
  void pauseTimer() {
    if (_engine.state != GameState.playing || _isPaused) {
      return;
    }

    if (_questionStartedAt != null) {
      final Duration sinceStart = _clock().difference(_questionStartedAt!);
      if (sinceStart > Duration.zero) {
        _elapsedBeforePause += sinceStart;
      }
      if (_elapsedBeforePause > totalQuestionDuration) {
        _elapsedBeforePause = totalQuestionDuration;
      }
    }

    _questionStartedAt = null;
    _cancelTimer();
    _isPaused = true;
    notifyListeners();
  }

  /// Resumes a paused countdown from the exact remaining duration.
  ///
  /// If remaining time is already `<= 0`, immediately triggers a timeout
  /// auto-advance instead of restarting the ticker.
  void resumeTimer() {
    if (_engine.state != GameState.playing || !_isPaused) {
      return;
    }

    _isPaused = false;
    _questionStartedAt = _clock();

    if (remainingDuration <= Duration.zero) {
      _handleTimeout();
      return;
    }

    _startTimerIfEnabled();
    notifyListeners();
  }

  /// Submits [chosenOption] for the active question using the current
  /// timestamp-computed [remainingSeconds].
  void submitAnswer(String chosenOption) {
    final int remaining = remainingSeconds;
    _engine.submitAnswer(chosenOption, remainingSeconds: remaining);
    _selectedOption = null;
    _syncTimerAfterQuestionEnd();
    notifyListeners();
  }

  /// Convenience helper that submits the currently highlighted [selectedOption].
  ///
  /// Throws [GameStateException] if no option is currently selected or if the
  /// game is not playing.
  void submitSelectedAnswer() {
    final String? option = _selectedOption;
    if (option == null) {
      throw GameStateException(
        currentState: _engine.state,
        action: 'submitSelectedAnswer',
        message: 'No option is currently selected to submit.',
      );
    }
    submitAnswer(option);
  }

  /// Activates the once-per-game 50/50 lifeline on the active question.
  void useFiftyFifty() {
    _engine.useFiftyFifty();
    if (_selectedOption != null &&
        _engine.eliminatedOptions.contains(_selectedOption)) {
      _selectedOption = null;
    }
    notifyListeners();
  }

  /// Activates the once-per-game Skip lifeline on the active question.
  void skipQuestion() {
    final int remaining = remainingSeconds;
    _engine.skipQuestion(remainingSeconds: remaining);
    _selectedOption = null;
    _syncTimerAfterQuestionEnd();
    notifyListeners();
  }

  /// Explicitly ends an active session (`playing -> finished`).
  void endGame() {
    _engine.endGame();
    _selectedOption = null;
    _clearTimerState();
    notifyListeners();
  }

  /// Cancels any active timer and returns cleanly to [GameState.setup] with a
  /// fresh [GameEngine] for a new match.
  void reset() {
    _clearTimerState();
    _selectedOption = null;
    _engine = GameEngine(scoreCalculator: _scoreCalculator, random: _random);
    notifyListeners();
  }

  void _handleTimeout() {
    _cancelTimer();
    _selectedOption = null;
    _engine.handleTimeout();
    _syncTimerAfterQuestionEnd();
    notifyListeners();
  }

  void _syncTimerAfterQuestionEnd() {
    if (_engine.state == GameState.playing) {
      _resetQuestionClock();
      _startTimerIfEnabled();
    } else {
      _clearTimerState();
    }
  }

  void _resetQuestionClock() {
    _elapsedBeforePause = Duration.zero;
    _questionStartedAt = _clock();
    _isPaused = false;
  }

  void _clearTimerState() {
    _cancelTimer();
    _questionStartedAt = null;
    _elapsedBeforePause = Duration.zero;
    _isPaused = false;
  }

  void _startTimerIfEnabled() {
    _cancelTimer();
    if (!_enableAutoTimer) {
      return;
    }
    _timer = _timerFactory(_tickInterval, (Timer _) => tickTimer());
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
