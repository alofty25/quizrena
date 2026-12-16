import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `match_answers` table.
class MatchAnswerDao {
  MatchAnswerDao(this.db);

  final DatabaseExecutor db;

  Future<void> insert(Map<String, Object?> answer) async {
    await db.insert('match_answers', answer);
  }

  Future<void> insertAll(List<Map<String, Object?>> answers) async {
    final Batch batch = db.batch();
    for (final Map<String, Object?> answer in answers) {
      batch.insert('match_answers', answer);
    }
    await batch.commit(noResult: true);
  }

  /// A participant's answers in question order. Uses idx_answers_order.
  Future<List<Map<String, Object?>>> findByParticipant(String participantId) {
    return db.query(
      'match_answers',
      where: 'participant_id = ?',
      whereArgs: <Object?>[participantId],
      orderBy: 'question_number',
    );
  }

  Future<List<Map<String, Object?>>> findCategoryAccuracy({
    String? playerId,
    int limit = 6,
  }) {
    final String player = playerId == null
        ? 'AND p.seat = 1 '
        : 'AND p.player_id = ? ';
    return db.rawQuery(
      'SELECT c.name AS category, SUM(a.is_correct) AS correct, '
      'COUNT(a.id) AS total '
      'FROM match_answers a '
      'JOIN match_participants p ON p.id = a.participant_id '
      'JOIN matches m ON m.id = p.match_id '
      'LEFT JOIN cached_questions q ON q.id = a.cached_question_id '
      'LEFT JOIN pack_questions pq ON pq.id = a.pack_question_id '
      'JOIN categories c ON c.id = COALESCE(q.category_id, pq.category_id) '
      "WHERE m.status = 'finished' "
      '$player'
      'GROUP BY c.id '
      'ORDER BY total DESC, c.name '
      'LIMIT ?',
      <Object?>[?playerId, limit],
    );
  }
}
