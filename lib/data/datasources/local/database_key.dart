import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/constants/storage_keys.dart';

/// The SQLCipher key of the local database.
///
/// Made on first launch from a secure random source and kept in secure
/// storage, which on Android is protected by a key in the Android Keystore.
/// The key is never in the code or next to the database file.
class DatabaseKey {
  DatabaseKey({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  Future<String> read() async {
    final String? saved = await _storage.read(key: StorageKeys.databaseKey);
    if (saved != null) {
      return saved;
    }
    final String key = _newKey();
    await _storage.write(key: StorageKeys.databaseKey, value: key);
    return key;
  }

  /// 32 random bytes (256 bits) as hex.
  static String _newKey() {
    final Random random = Random.secure();
    return List<String>.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}
