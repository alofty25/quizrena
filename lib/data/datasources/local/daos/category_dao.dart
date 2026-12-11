import 'package:sqflite/sqflite.dart';

/// Rows of the `categories` table (cached Open Trivia DB list).
class CategoryDao {
  CategoryDao(this.db);

  final DatabaseExecutor db;

  /// Inserts new categories and refreshes existing ones.
  /// An upsert, not REPLACE: REPLACE deletes the row first, which the
  /// foreign keys from questions and matches would block.
  Future<void> upsertAll(List<Map<String, Object?>> categories) async {
    final Batch batch = db.batch();
    for (final Map<String, Object?> category in categories) {
      batch.rawInsert(
        'INSERT INTO categories (id, name, last_updated) VALUES (?, ?, ?) '
        'ON CONFLICT (id) DO UPDATE SET '
        'name = excluded.name, last_updated = excluded.last_updated',
        <Object?>[category['id'], category['name'], category['last_updated']],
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
