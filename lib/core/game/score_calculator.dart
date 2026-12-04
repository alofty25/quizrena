/// Immutable breakdown of points and streak resulting from a single question.
class ScoreBreakdown {
  const ScoreBreakdown({
    required this.basePoints,
    required this.timeBonus,
    required this.streakBonus,
    required this.newStreak,
  });

  /// Base points awarded (`100` for correct, `0` for wrong/timeout/skip).
  final int basePoints;

  /// Speed bonus awarded (`0`..`50` for correct, `0` otherwise).
  final int timeBonus;

  /// Consecutive-answer bonus (`0`..`100` for correct, `0` otherwise).
  final int streakBonus;

  /// Updated streak count after evaluating this question.
  final int newStreak;

  /// Total points earned on this question.
  int get totalPoints => basePoints + timeBonus + streakBonus;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is ScoreBreakdown &&
        other.basePoints == basePoints &&
        other.timeBonus == timeBonus &&
        other.streakBonus == streakBonus &&
        other.newStreak == newStreak;
  }

  @override
  int get hashCode =>
      Object.hash(basePoints, timeBonus, streakBonus, newStreak);

  @override
  String toString() {
    return 'ScoreBreakdown(base: $basePoints, time: $timeBonus, '
        'streak: $streakBonus, total: $totalPoints, newStreak: $newStreak)';
  }
}

/// Pure, deterministic scoring calculator for Quizrena trivia questions.
///
/// Scoring rules (see `docs/scoring_rules.md`):
/// - **Base points:** `100` for a correct answer; `0` for wrong, timeout, or
///   skip.
/// - **Time bonus:** `round(50 * (remainingSeconds / totalQuestionSeconds))`,
///   clamped to `[0, 50]` for correct answers; `0` otherwise.
/// - **Streak bonus:** `min(100, 20 * (newStreak - 1))` on consecutive correct
///   answers (`1st = +0`, `2nd = +20`, ..., `6th+ = +100`); `0` otherwise.
/// - Any wrong answer, timeout, or skip resets the streak to `0`.
class ScoreCalculator {
  const ScoreCalculator();

  /// Base points awarded for a correct answer.
  static const int baseCorrectPoints = 100;

  /// Points awarded for an incorrect answer, timeout, or skip.
  static const int incorrectPoints = 0;

  /// Maximum speed bonus awarded for an immediate correct answer.
  static const int maxTimeBonus = 50;

  /// Additional points per consecutive correct answer beyond the first.
  static const int streakBonusStep = 20;

  /// Cap on the per-question streak bonus (reached at a 6-question streak).
  static const int maxStreakBonus = 100;

  /// Base points for a single question outcome.
  int calculateBasePoints({required bool isCorrect}) {
    return isCorrect ? baseCorrectPoints : incorrectPoints;
  }

  /// Speed bonus for a single question outcome.
  ///
  /// Throws [ArgumentError] if [totalQuestionSeconds] is not positive.
  int calculateTimeBonus({
    required bool isCorrect,
    required num remainingSeconds,
    required num totalQuestionSeconds,
  }) {
    if (totalQuestionSeconds <= 0) {
      throw ArgumentError.value(
        totalQuestionSeconds,
        'totalQuestionSeconds',
        'Total question duration must be greater than zero.',
      );
    }
    if (!isCorrect) {
      return 0;
    }
    final double ratio = remainingSeconds / totalQuestionSeconds;
    return (maxTimeBonus * ratio).round().clamp(0, maxTimeBonus);
  }

  /// Consecutive-answer bonus for the updated streak [streakAfterAnswer].
  ///
  /// Throws [ArgumentError] if [streakAfterAnswer] is negative.
  int calculateStreakBonus({
    required bool isCorrect,
    required int streakAfterAnswer,
  }) {
    if (streakAfterAnswer < 0) {
      throw ArgumentError.value(
        streakAfterAnswer,
        'streakAfterAnswer',
        'Streak cannot be negative.',
      );
    }
    if (!isCorrect || streakAfterAnswer <= 1) {
      return 0;
    }
    final int rawBonus = (streakAfterAnswer - 1) * streakBonusStep;
    return rawBonus.clamp(0, maxStreakBonus);
  }

  /// Computes the complete [ScoreBreakdown] for a question outcome given the
  /// player's [currentStreak] prior to answering.
  ScoreBreakdown calculate({
    required bool isCorrect,
    required num remainingSeconds,
    required num totalQuestionSeconds,
    required int currentStreak,
  }) {
    if (currentStreak < 0) {
      throw ArgumentError.value(
        currentStreak,
        'currentStreak',
        'Current streak cannot be negative.',
      );
    }
    if (totalQuestionSeconds <= 0) {
      throw ArgumentError.value(
        totalQuestionSeconds,
        'totalQuestionSeconds',
        'Total question duration must be greater than zero.',
      );
    }

    if (!isCorrect) {
      return const ScoreBreakdown(
        basePoints: incorrectPoints,
        timeBonus: 0,
        streakBonus: 0,
        newStreak: 0,
      );
    }

    final int newStreak = currentStreak + 1;
    final int basePoints = calculateBasePoints(isCorrect: true);
    final int timeBonus = calculateTimeBonus(
      isCorrect: true,
      remainingSeconds: remainingSeconds,
      totalQuestionSeconds: totalQuestionSeconds,
    );
    final int streakBonus = calculateStreakBonus(
      isCorrect: true,
      streakAfterAnswer: newStreak,
    );

    return ScoreBreakdown(
      basePoints: basePoints,
      timeBonus: timeBonus,
      streakBonus: streakBonus,
      newStreak: newStreak,
    );
  }
}
