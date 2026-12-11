import 'package:sqflite_sqlcipher/sqflite.dart';

/// Rows of the `players` table.
class PlayerDao {
  PlayerDao(this.db);

  final DatabaseExecutor db;

  Future<void> insert(Map<String, Object?> player) async {
    await db.insert('players', player);
  }

  Future<int> update(String id, Map<String, Object?> values) {
    return db.update(
      'players',
      values,
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<Map<String, Object?>?> findById(String id) async {
    final List<Map<String, Object?>> rows = await db.query(
      'players',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Is the nickname used by another registered player on this device?
  /// Case-insensitive (the column is NOCASE).
  Future<bool> isNicknameTaken(String nickname) async {
    final List<Map<String, Object?>> rows = await db.query(
      'players',
      columns: <String>['id'],
      where: 'nickname = ? AND is_guest = 0 AND is_remote = 0',
      whereArgs: <Object?>[nickname],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}
