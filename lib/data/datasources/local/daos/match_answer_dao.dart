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

  /// A participant's answers in question order, with the question text, for
  /// the match review. Covers cached and pack questions. Uses idx_answers_order.
  Future<List<Map<String, Object?>>> findReview(String participantId) {
    return db.rawQuery(
      'SELECT a.question_number, a.chosen_answer, a.is_correct, '
      'a.time_taken_ms, '
      'COALESCE(a.cached_question_id, a.pack_question_id) AS question_id, '
      'COALESCE(q.type, pq.type) AS type, '
      'COALESCE(q.difficulty, pq.difficulty) AS difficulty, '
      'COALESCE(q.question, pq.question) AS question, '
      'COALESCE(q.correct_answer, pq.correct_answer) AS correct_answer, '
      'COALESCE(q.incorrect_answers, pq.incorrect_answers) '
      'AS incorrect_answers, '
      'c.name AS category '
      'FROM match_answers a '
      'LEFT JOIN cached_questions q ON q.id = a.cached_question_id '
      'LEFT JOIN pack_questions pq ON pq.id = a.pack_question_id '
      'LEFT JOIN categories c '
      'ON c.id = COALESCE(q.category_id, pq.category_id) '
      'WHERE a.participant_id = ? '
      'ORDER BY a.question_number',
      <Object?>[participantId],
    );
  }
}
