import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/storage_keys.dart';

/// ViewModel that owns persisted app settings: voice auto-read and
/// notifications on/off.
///
/// Views observe it via Provider and mutations persist to [SharedPreferences].
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({
    bool initialAutoReadQuestions = defaultAutoReadQuestions,
    bool initialNotificationsEnabled = defaultNotificationsEnabled,
  }) : _autoReadQuestions = initialAutoReadQuestions,
       _notificationsEnabled = initialNotificationsEnabled;

  static const bool defaultAutoReadQuestions = true;
  static const bool defaultNotificationsEnabled = true;

  bool _autoReadQuestions;
  bool _notificationsEnabled;
  bool _loaded = false;

  /// Whether questions and their options A–D are read aloud automatically.
  bool get autoReadQuestions => _autoReadQuestions;

  /// Whether reminders and challenge alerts are on.
  bool get notificationsEnabled => _notificationsEnabled;

  /// Whether persisted settings have been loaded at least once.
  bool get isLoaded => _loaded;

  /// Loads persisted settings from [SharedPreferences].
  Future<void> loadSettings() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _autoReadQuestions =
        prefs.getBool(StorageKeys.autoReadQuestions) ??
        defaultAutoReadQuestions;
    _notificationsEnabled =
        prefs.getBool(StorageKeys.notificationsEnabled) ??
        defaultNotificationsEnabled;
    _loaded = true;
    notifyListeners();
  }

  /// Alias for [loadSettings].
  Future<void> init() => loadSettings();

  /// Updates [autoReadQuestions], notifies listeners immediately, and persists
  /// the choice locally.
  Future<void> setAutoReadQuestions(bool enabled) async {
    if (enabled == _autoReadQuestions) {
      return;
    }
    _autoReadQuestions = enabled;
    notifyListeners();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(StorageKeys.autoReadQuestions, enabled);
  }

  /// Flips [autoReadQuestions] and persists the new value.
  Future<void> toggleAutoReadQuestions() {
    return setAutoReadQuestions(!_autoReadQuestions);
  }

  /// Updates [notificationsEnabled], notifies listeners immediately, and
  /// persists the choice locally.
  Future<void> setNotificationsEnabled(bool enabled) async {
    if (enabled == _notificationsEnabled) {
      return;
    }
    _notificationsEnabled = enabled;
    notifyListeners();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(StorageKeys.notificationsEnabled, enabled);
  }
}
