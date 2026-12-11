import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `question_packs` table.
class QuestionPackDao {
  QuestionPackDao(this.db);

  final DatabaseExecutor db;

  Future<void> insert(Map<String, Object?> pack) async {
    await db.insert('question_packs', pack);
  }

  Future<int> update(String id, Map<String, Object?> values) {
    return db.update(
      'question_packs',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<Map<String, Object?>?> findById(String id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'question_packs',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// A player's packs that are not deleted, by title.
  Future<List<Map<String, Object?>>> findByOwner(String ownerId) {
    return db.query(
      'question_packs',
      where: 'owner_id = ? AND deleted_at IS NULL',
      whereArgs: <Object?>[ownerId],
      orderBy: 'title',
    );
  }

  /// Hides a pack that has been played (its matches still point to it).
  Future<int> softDelete(String id, int deletedAt) {
    return update(id, <String, Object?>{'deleted_at': deletedAt});
  }

  /// Removes a pack that was never played, with its questions.
  Future<int> delete(String id) {
    return db.delete(
      'question_packs',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }
}
