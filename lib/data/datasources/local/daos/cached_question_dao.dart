import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `cached_questions` table and the offline rotation.
class CachedQuestionDao {
  CachedQuestionDao(this.db);

  final DatabaseExecutor db;

  /// Stores fetched questions. A question that is already cached (same id)
  /// is skipped, so its `used_at` is kept.
  Future<void> insertAll(List<Map<String, Object?>> questions) async {
    final Batch batch = db.batch();
    for (final Map<String, Object?> question in questions) {
      batch.insert(
        'cached_questions',
        question,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<Map<String, Object?>?> findById(String id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'cached_questions',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Questions of a category not played offline yet, in random order.
  /// Uses idx_cached_questions_rotation.
  Future<List<Map<String, Object?>>> findUnused(
    int categoryId, {
    String? difficulty,
    int limit = 10,
  }) {
    return db.query(
      'cached_questions',
      where: difficulty == null
          ? 'category_id = ? AND used_at IS NULL'
          : 'category_id = ? AND used_at IS NULL AND difficulty = ?',
      whereArgs: <Object?>[categoryId, ?difficulty],
      orderBy: 'RANDOM()',
      limit: limit,
    );
  }

  Future<int> countUnused(int categoryId) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM cached_questions '
      'WHERE category_id = ? AND used_at IS NULL',
      <Object?>[categoryId],
    );
    return rows.first['total']! as int;
  }

  Future<void> markUsed(List<String> ids, int usedAt) async {
    if (ids.isEmpty) {
      return;
    }
    final String marks = List<String>.filled(ids.length, '?').join(', ');
    await db.rawUpdate(
      'UPDATE cached_questions SET used_at = ? WHERE id IN ($marks)',
      <Object?>[usedAt, ...ids],
    );
  }

  /// Starts the rotation again once every question of a category was used.
  Future<int> resetCategory(int categoryId) {
    return db.update(
      'cached_questions',
      <String, Object?>{'used_at': null},
      where: 'category_id = ?',
      whereArgs: <Object?>[categoryId],
    );
  }
}
