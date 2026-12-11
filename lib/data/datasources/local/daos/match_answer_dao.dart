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
}
