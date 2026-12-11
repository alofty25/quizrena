import 'dart:math';

import 'difficulty_model.dart';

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

/// Picks the next difficulty from the player's recent rounds with the
/// XGBoost [model].
///
/// The model sees the last [window] rounds played at the current difficulty:
/// their accuracy, average answer time, the level and how many rounds there
/// are. It only runs after [minRounds] rounds at a level, so one lucky or bad
/// round does not flip it, and rounds from an older level do not count.
class AdaptiveDifficulty {
  const AdaptiveDifficulty(this.model, {this.window = 3, this.minRounds = 2});

  static const List<String> levels = ['easy', 'medium', 'hard'];
  static const String start = 'medium';

  final DifficultyModel model;
  final int window;
  final int minRounds;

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
    final double accuracy = correct / total;
    final double seconds =
        run.fold(0.0, (sum, r) => sum + r.averageTimeMs * r.total) /
        total /
        1000;

    final List<double> probabilities = model.probabilities([
      accuracy,
      seconds,
      levels.indexOf(current).toDouble(),
      run.length.toDouble(),
    ]);
    // Most likely level, at most one step from the current one
    final int index = levels.indexOf(current);
    int best = index;
    for (int i = max(0, index - 1); i <= min(2, index + 1); i++) {
      if (probabilities[i] > probabilities[best]) best = i;
    }
    final String next = levels[best];
    final int sure = (probabilities[best] * 100).round();

    final String summary =
        '${(accuracy * 100).round()}% correct, '
        '${seconds.toStringAsFixed(1)}s per answer '
        'in your last ${run.length} ${label(current)} rounds';
    if (next == current) {
      return DifficultyDecision(
        current,
        'Staying at ${label(current)} ($sure% sure): $summary',
      );
    }
    final String move = best > index ? 'Up' : 'Down';
    return DifficultyDecision(
      next,
      '$move to ${label(next)} ($sure% sure): $summary',
    );
  }

  static String label(String difficulty) =>
      difficulty[0].toUpperCase() + difficulty.substring(1);
}
