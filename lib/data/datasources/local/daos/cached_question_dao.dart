import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `cached_questions` table and the offline rotation.
///
/// A null category means every category, a null difficulty every difficulty.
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

  /// Questions not played offline yet, in random order.
  /// Uses idx_cached_questions_rotation.
  Future<List<Map<String, Object?>>> findUnused(
    int? categoryId, {
    String? difficulty,
    int limit = 10,
  }) {
    final _Filter filter = _Filter(categoryId, difficulty, unusedOnly: true);
    return db.query(
      'cached_questions',
      where: filter.where,
      whereArgs: filter.args,
      orderBy: 'RANDOM()',
      limit: limit,
    );
  }

  Future<int> countUnused(int? categoryId, {String? difficulty}) {
    return _count(_Filter(categoryId, difficulty, unusedOnly: true));
  }

  Future<int> countAll(int? categoryId, {String? difficulty}) {
    return _count(_Filter(categoryId, difficulty));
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
  Future<int> resetCategory(int? categoryId, {String? difficulty}) {
    final _Filter filter = _Filter(categoryId, difficulty);
    return db.update(
      'cached_questions',
      <String, Object?>{'used_at': null},
      where: filter.where,
      whereArgs: filter.args,
    );
  }

  Future<int> _count(_Filter filter) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM cached_questions '
      'WHERE ${filter.where ?? '1'}',
      filter.args,
    );
    return rows.first['total']! as int;
  }
}

class _Filter {
  _Filter(int? categoryId, String? difficulty, {bool unusedOnly = false}) {
    if (categoryId != null) {
      _parts.add('category_id = ?');
      args.add(categoryId);
    }
    if (difficulty != null) {
      _parts.add('difficulty = ?');
      args.add(difficulty);
    }
    if (unusedOnly) {
      _parts.add('used_at IS NULL');
    }
  }

  final List<String> _parts = <String>[];
  final List<Object?> args = <Object?>[];

  String? get where => _parts.isEmpty ? null : _parts.join(' AND ');
}
