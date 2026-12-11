import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `pack_questions` table.
class PackQuestionDao {
  PackQuestionDao(this.db);

  final DatabaseExecutor db;

  Future<void> insertAll(List<Map<String, Object?>> questions) async {
    final Batch batch = db.batch();
    for (final Map<String, Object?> question in questions) {
      batch.insert('pack_questions', question);
    }
    await batch.commit(noResult: true);
  }

  Future<int> update(String id, Map<String, Object?> values) {
    return db.update(
      'pack_questions',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// A pack's questions in order. Uses idx_pack_questions_order.
  Future<List<Map<String, Object?>>> findByPack(String packId) {
    return db.query(
      'pack_questions',
      where: 'pack_id = ?',
      whereArgs: <Object?>[packId],
      orderBy: 'position',
    );
  }

  Future<int> delete(String id) {
    return db.delete(
      'pack_questions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<int> deleteByPack(String packId) {
    return db.delete(
      'pack_questions',
      where: 'pack_id = ?',
      whereArgs: <Object?>[packId],
    );
  }
}
