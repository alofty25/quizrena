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
}
