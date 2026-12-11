import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `categories` table (cached Open Trivia DB list).
class CategoryDao {
  CategoryDao(this.db);

  final DatabaseExecutor db;

  /// Inserts new categories and refreshes existing ones.
  ///
  /// Not REPLACE: REPLACE deletes the row first, which the foreign keys from
  /// questions and matches would block. Not `ON CONFLICT DO UPDATE` either:
  /// that needs SQLite 3.24, and Android only ships it from Android 11.
  /// So each row is updated first, then inserted only if it did not exist.
  Future<void> upsertAll(List<Map<String, Object?>> categories) async {
    final Batch batch = db.batch();
    for (final Map<String, Object?> category in categories) {
      batch.update(
        'categories',
        <String, Object?>{
          'name': category['name'],
          'last_updated': category['last_updated'],
        },
        where: 'id = ?',
        whereArgs: <Object?>[category['id']],
      );
      batch.insert(
        'categories',
        category,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<Map<String, Object?>>> findAll() {
    return db.query('categories', orderBy: 'name');
  }

  Future<Map<String, Object?>?> findById(int id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Oldest refresh time, or null when no category is cached yet.
  Future<int?> oldestUpdate() async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT MIN(last_updated) AS oldest FROM categories',
    );
    return rows.first['oldest'] as int?;
  }
}
