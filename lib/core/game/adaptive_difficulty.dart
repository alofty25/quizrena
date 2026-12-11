/// One finished round, as used by [AdaptiveDifficulty].
class RoundResult {
  const RoundResult({
    required this.difficulty,
    required this.correct,
    required this.total,
    required this.averageTimeMs,
  });

  /// `easy`, `medium` or `hard`.
  final String difficulty;
  final int correct;
  final int total;
  final double averageTimeMs;
}

/// The difficulty picked for the next round and why.
class DifficultyDecision {
  const DifficultyDecision(this.difficulty, this.reason);

  final String difficulty;
  final String reason;
}

/// Picks the next difficulty from the player's recent rounds.
///
/// Rule: look at the last [window] rounds played at the current difficulty.
/// Each answer is worth 75% accuracy and 25% speed. A score of [raiseAt] or
/// more moves one level up, [lowerAt] or less one level down, anything in
/// between stays. At least [minRounds] rounds at a level are needed before
/// it changes, so one lucky or bad round does not flip it.
class AdaptiveDifficulty {
  const AdaptiveDifficulty({
    this.window = 3,
    this.minRounds = 2,
    this.secondsPerQuestion = 15,
    this.raiseAt = 0.7,
    this.lowerAt = 0.45,
  });

  static const List<String> levels = ['easy', 'medium', 'hard'];
  static const String start = 'medium';

  final int window;
  final int minRounds;
  final int secondsPerQuestion;
  final double raiseAt;
  final double lowerAt;

  /// [recent] is newest first.
  DifficultyDecision next(List<RoundResult> recent) {
    final List<RoundResult> rounds = recent
        .where((r) => r.total > 0 && levels.contains(r.difficulty))
        .toList();
    if (rounds.isEmpty) {
      return const DifficultyDecision(
        start,
        'No rounds yet, starting at Medium',
      );
    }

    final String current = rounds.first.difficulty;
    final List<RoundResult> run = rounds
        .takeWhile((r) => r.difficulty == current)
        .take(window)
        .toList();
    if (run.length < minRounds) {
      final int left = minRounds - run.length;
      return DifficultyDecision(
        current,
        'Play $left more ${left == 1 ? 'round' : 'rounds'} at '
        '${label(current)} to adjust',
      );
    }

    final int total = run.fold(0, (sum, r) => sum + r.total);
    final int correct = run.fold(0, (sum, r) => sum + r.correct);
    final double timeMs =
        run.fold(0.0, (sum, r) => sum + r.averageTimeMs * r.total) / total;

    final double accuracy = correct / total;
    final double speed = (1 - timeMs / (secondsPerQuestion * 1000)).clamp(
      0.0,
      1.0,
    );
    final double score = 0.75 * accuracy + 0.25 * speed;

    final int index = levels.indexOf(current);
    String next = current;
    if (score >= raiseAt && index < levels.length - 1) {
      next = levels[index + 1];
    } else if (score <= lowerAt && index > 0) {
      next = levels[index - 1];
    }

    final String summary =
        '${(accuracy * 100).round()}% correct, '
        '${(timeMs / 1000).toStringAsFixed(1)}s per answer '
        'in your last ${run.length} ${label(current)} rounds';
    if (next == current) {
      return DifficultyDecision(
        current,
        'Staying at ${label(current)}: $summary',
      );
    }
    final String move = levels.indexOf(next) > index ? 'Up' : 'Down';
    return DifficultyDecision(next, '$move to ${label(next)}: $summary');
  }

  static String label(String difficulty) =>
      difficulty[0].toUpperCase() + difficulty.substring(1);
}
