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

  /// Whether Game Setup picks the difficulty from recent rounds.
  static const String adaptiveDifficulty = 'adaptive_difficulty';

  /// Persisted toggle for automatically reading questions and options aloud.
  static const String autoReadQuestions = 'auto_read_questions';

  /// Persisted toggle for reminders and challenge alerts.
  static const String notificationsEnabled = 'notifications_enabled';

  /// Language the questions are shown in (`english` | `arabic`).
  static const String questionLanguage = 'question_language';

  /// Open Trivia DB session token used to avoid repeat questions.
  static const String triviaSessionToken = 'trivia_session_token';
}
