import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `pending_scores` table: scores waiting to be uploaded.
class PendingScoreDao {
  PendingScoreDao(this.db);

  final DatabaseExecutor db;

  /// Queues a score. A participant's score is only queued once.
  Future<void> enqueue(Map<String, Object?> score) async {
    await db.insert(
      'pending_scores',
      score,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Scores not uploaded yet, oldest first. Uses idx_pending_scores_queue.
  Future<List<Map<String, Object?>>> findWaiting({int limit = 20}) {
    return db.query(
      'pending_scores',
      where: "status IN ('pending', 'failed')",
      orderBy: 'created_at',
      limit: limit,
    );
  }

  // Guests and other accounts on this phone are left out
  static const String _waitingForPlayer =
      'FROM pending_scores s '
      'JOIN match_participants p ON p.id = s.participant_id '
      'JOIN matches m ON m.id = p.match_id '
      'JOIN players pl ON pl.id = p.player_id '
      "WHERE s.status IN ('pending', 'failed') "
      'AND p.player_id = ? AND pl.is_guest = 0';

  /// A registered player's scores not uploaded yet, oldest first, with the
  /// match details the upload needs.
  Future<List<Map<String, Object?>>> findWaitingFor(String playerId) {
    return db.rawQuery(
      'SELECT s.participant_id, s.week_key, s.attempts, s.last_attempt_at, '
      'p.score, p.correct_count, m.question_count, m.category_id, '
      'm.difficulty, m.finished_at, m.challenge_id '
      '$_waitingForPlayer '
      'ORDER BY s.created_at, s.rowid',
      <Object?>[playerId],
    );
  }

  Future<int> countWaitingFor(String playerId) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS total $_waitingForPlayer',
      <Object?>[playerId],
    );
    return rows.first['total']! as int;
  }

  Future<int> countWaiting() async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM pending_scores '
      "WHERE status IN ('pending', 'failed')",
    );
    return rows.first['total']! as int;
  }

  Future<int> markSubmitted(String participantId, int at) {
    return db.rawUpdate(
      "UPDATE pending_scores SET status = 'submitted', "
      'attempts = attempts + 1, last_attempt_at = ?, last_error = NULL '
      'WHERE participant_id = ?',
      <Object?>[at, participantId],
    );
  }

  Future<int> markFailed(String participantId, int at, String error) {
    return db.rawUpdate(
      "UPDATE pending_scores SET status = 'failed', "
      'attempts = attempts + 1, last_attempt_at = ?, last_error = ? '
      'WHERE participant_id = ?',
      <Object?>[at, error, participantId],
    );
  }
}
