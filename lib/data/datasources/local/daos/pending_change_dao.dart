import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `pending_changes` table: shared packs and sent challenges
/// waiting to be uploaded. One row per entity.
class PendingChangeDao {
  PendingChangeDao(this.db);

  final DatabaseExecutor db;

  Future<void> insert(Map<String, Object?> change) async {
    await db.insert('pending_changes', change);
  }

  Future<int> update(String id, Map<String, Object?> values) {
    return db.update(
      'pending_changes',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  /// The queued change of an entity, if any (to merge a new edit into it).
  Future<Map<String, Object?>?> findByEntity(
    String entityType,
    String entityId,
  ) async {
    final List<Map<String, Object?>> rows = await db.query(
      'pending_changes',
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: <Object?>[entityType, entityId],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Changes not uploaded yet, oldest first. Uses idx_pending_changes_queue.
  Future<List<Map<String, Object?>>> findWaiting({int limit = 20}) {
    return db.query(
      'pending_changes',
      where: "status IN ('pending', 'failed')",
      orderBy: 'created_at',
      limit: limit,
    );
  }

  Future<int> markSubmitted(String id, int at) {
    return db.rawUpdate(
      "UPDATE pending_changes SET status = 'submitted', "
      'attempts = attempts + 1, last_attempt_at = ?, last_error = NULL '
      'WHERE id = ?',
      <Object?>[at, id],
    );
  }

  Future<int> markFailed(String id, int at, String error) {
    return db.rawUpdate(
      "UPDATE pending_changes SET status = 'failed', "
      'attempts = attempts + 1, last_attempt_at = ?, last_error = ? '
      'WHERE id = ?',
      <Object?>[at, error, id],
    );
  }

  Future<int> delete(String id) {
    return db.delete(
      'pending_changes',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }
}
