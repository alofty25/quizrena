/// One finished match as it is sent to Firestore: to the leaderboards, or to
/// its challenge when [challengeId] is set.
class ScoreUpload {
  const ScoreUpload({
    required this.participantId,
    required this.uid,
    required this.nickname,
    required this.score,
    required this.correctCount,
    required this.questionCount,
    required this.weekKey,
    required this.finishedAt,
    this.challengeId,
    this.categoryId,
    this.difficulty,
  });

  /// Id of the local row and of the Firestore document.
  final String participantId;
  final String uid;
  final String nickname;
  final int score;
  final int correctCount;
  final int questionCount;

  /// ISO week in UTC, e.g. `2026-W51`.
  final String weekKey;
  final DateTime finishedAt;

  /// Set for a challenge match, which does not count for the leaderboards.
  final String? challengeId;
  final int? categoryId;
  final String? difficulty;

  /// One document per player and week.
  String get weeklyId => '${weekKey}_$uid';

  /// Whether this score replaces the player's [weeklyBest] so far. An equal
  /// score does not: the one reached first stays.
  bool beats(int? weeklyBest) => weeklyBest == null || score > weeklyBest;
}
