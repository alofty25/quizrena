import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `match_participants` table.
class MatchParticipantDao {
  MatchParticipantDao(this.db);

  final DatabaseExecutor db;

  Future<void> insertAll(List<Map<String, Object?>> participants) async {
    final Batch batch = db.batch();
    for (final Map<String, Object?> participant in participants) {
      batch.insert('match_participants', participant);
    }
    await batch.commit(noResult: true);
  }

  Future<int> update(String id, Map<String, Object?> values) {
    return db.update(
      'match_participants',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// Players of a match in turn order. Uses idx_participants_seat.
  Future<List<Map<String, Object?>>> findByMatch(String matchId) {
    return db.query(
      'match_participants',
      where: 'match_id = ?',
      whereArgs: <Object?>[matchId],
      orderBy: 'seat',
    );
  }

  /// A player's accuracy per category over finished matches.
  /// `category_id` is null for "any category" and pack matches.
  /// Each row: category_id, category_name, correct, total, accuracy (0-100).
  Future<List<Map<String, Object?>>> findAccuracyByCategory(String playerId) {
    return db.rawQuery(
      'SELECT m.category_id, c.name AS category_name, '
      'SUM(p.correct_count) AS correct, SUM(m.question_count) AS total, '
      'ROUND(100.0 * SUM(p.correct_count) / SUM(m.question_count), 1) '
      'AS accuracy '
      'FROM match_participants p '
      'JOIN matches m ON m.id = p.match_id '
      'LEFT JOIN categories c ON c.id = m.category_id '
      "WHERE p.player_id = ? AND m.status = 'finished' "
      'GROUP BY m.category_id '
      'ORDER BY c.name',
      <Object?>[playerId],
    );
  }
}
