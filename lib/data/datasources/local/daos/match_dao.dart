import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `matches` table.
class MatchDao {
  MatchDao(this.db);

  final DatabaseExecutor db;

  Future<void> insert(Map<String, Object?> match) async {
    await db.insert('matches', match);
  }

  Future<int> update(String id, Map<String, Object?> values) {
    return db.update(
      'matches',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<Map<String, Object?>?> findById(String id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'matches',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<int> finish(String id, int finishedAt) {
    return update(id, <String, Object?>{
      'status': 'finished',
      'finished_at': finishedAt,
    });
  }

  /// A player's finished matches, newest first, with the player's own
  /// result. Uses idx_participants_player and idx_matches_history.
  Future<List<Map<String, Object?>>> findHistory(
    String playerId, {
    int limit = 50,
  }) {
    return db.rawQuery(
      'SELECT m.*, p.id AS participant_id, p.score, p.correct_count, '
      'p.best_streak '
      'FROM matches m '
      'JOIN match_participants p ON p.match_id = m.id '
      "WHERE p.player_id = ? AND m.status = 'finished' "
      'ORDER BY m.finished_at DESC '
      'LIMIT ?',
      <Object?>[playerId, limit],
    );
  }

  /// The player's finished attempt at a challenge, if any. Each row: match_id,
  /// participant_id, finished_at. Uses idx_matches_challenge.
  Future<Map<String, Object?>?> findChallengeAttempt(
    String challengeId,
    String playerId,
  ) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT m.id AS match_id, p.id AS participant_id, m.finished_at '
      'FROM matches m '
      'JOIN match_participants p ON p.match_id = m.id '
      "WHERE m.challenge_id = ? AND m.status = 'finished' "
      'AND p.player_id = ? '
      'ORDER BY m.finished_at '
      'LIMIT 1',
      <Object?>[challengeId, playerId],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Was the daily challenge of [dailyDate] ('YYYY-MM-DD') finished?
  Future<bool> isDailyPlayed(String dailyDate) async {
    final List<Map<String, Object?>> rows = await db.query(
      'matches',
      columns: <String>['id'],
      where: "daily_date = ? AND status = 'finished'",
      whereArgs: <Object?>[dailyDate],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// A played pack can only be soft-deleted.
  Future<bool> isPackPlayed(String packId) async {
    final List<Map<String, Object?>> rows = await db.query(
      'matches',
      columns: <String>['id'],
      where: 'pack_id = ?',
      whereArgs: <Object?>[packId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<List<String>> findPlayedDays({
    String? playerId,
    int limit = 400,
  }) async {
    final String join = playerId == null
        ? ''
        : 'JOIN match_participants p '
              'ON p.match_id = m.id AND p.player_id = ? ';
    final List<Map<String, Object?>> rows = await db.rawQuery(
      "SELECT DISTINCT date(m.finished_at / 1000, 'unixepoch', 'localtime') "
      'AS day FROM matches m '
      '$join'
      "WHERE m.status = 'finished' AND m.finished_at IS NOT NULL "
      'ORDER BY day DESC '
      'LIMIT ?',
      playerId == null ? <Object?>[limit] : <Object?>[playerId, limit],
    );
    return <String>[
      for (final Map<String, Object?> row in rows) row['day']! as String,
    ];
  }

  Future<int?> findDailyScore(String dailyDate) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT p.score FROM matches m '
      'JOIN match_participants p ON p.match_id = m.id '
      "WHERE m.daily_date = ? AND m.status = 'finished' "
      'ORDER BY m.finished_at DESC, p.seat '
      'LIMIT 1',
      <Object?>[dailyDate],
    );
    return rows.isEmpty ? null : (rows.first['score']! as num).toInt();
  }

  Future<List<Map<String, Object?>>> findHistoryItems({
    String? playerId,
    int limit = 50,
  }) {
    final String player = playerId == null
        ? 'AND p.seat = 1 '
        : 'AND p.player_id = ? ';
    return db.rawQuery(
      'SELECT m.id AS match_id, m.mode, m.question_count, m.finished_at, '
      'p.id AS participant_id, p.score, p.correct_count, '
      'c.name AS category '
      'FROM matches m '
      'JOIN match_participants p ON p.match_id = m.id '
      'LEFT JOIN categories c ON c.id = m.category_id '
      "WHERE m.status = 'finished' "
      '$player'
      'ORDER BY m.finished_at DESC '
      'LIMIT ?',
      <Object?>[?playerId, limit],
    );
  }
}
