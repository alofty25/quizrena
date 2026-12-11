/// Keys used for local key-value persistence (SharedPreferences).
///
/// Keep every key in one place so renames stay a single-file change and
/// tests can reference the exact strings.
class StorageKeys {
  StorageKeys._();

  /// Persisted theme mode selection (`system` | `light` | `dark`).
  static const String themeMode = 'app_theme_mode';

  /// SQLCipher key of the local database (secure storage, not
  /// SharedPreferences).
  static const String databaseKey = 'database_key';

  /// Persisted toggle for automatically reading questions and options aloud.
  static const String autoReadQuestions = 'auto_read_questions';
}
