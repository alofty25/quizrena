int _percent(int correct, int total) {
  return total == 0 ? 0 : (correct * 100 / total).round();
}

/// Correct answers out of the answers given in one category.
class CategoryAccuracy {
  const CategoryAccuracy({
    required this.category,
    required this.correct,
    required this.total,
  });

  final String category;
  final int correct;
  final int total;

  /// Whole percent from 0 to 100, zero when nothing was answered.
  int get percent => _percent(correct, total);
}

/// How many questions of one finished match were answered correctly.
class AccuracyPoint {
  const AccuracyPoint({
    required this.finishedAt,
    required this.correct,
    required this.total,
  });

  final DateTime finishedAt;
  final int correct;
  final int total;

  int get percent => _percent(correct, total);
}

/// One row of the match history list.
class MatchSummary {
  const MatchSummary({
    required this.matchId,
    required this.participantId,
    required this.mode,
    required this.category,
    required this.score,
    required this.correctCount,
    required this.questionCount,
    required this.finishedAt,
  });

  final String matchId;
  final String participantId;
  final String mode;
  final String? category;
  final int score;
  final int correctCount;
  final int questionCount;
  final DateTime finishedAt;

  /// For example "Solo · Science", or just "Pass & Play" without a category.
  String get title {
    final String name = switch (mode) {
      'solo' => 'Solo',
      'pass_and_play' => 'Pass & Play',
      'challenge' => 'Challenge',
      _ => mode,
    };
    return category == null ? name : '$name · $category';
  }

  /// For example "10/12/2026".
  String get dateLabel =>
      '${finishedAt.day}/${finishedAt.month}/${finishedAt.year}';
}
