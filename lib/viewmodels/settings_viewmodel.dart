import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/storage_keys.dart';

/// ViewModel that owns persisted app settings, starting with voice auto-read.
///
/// Views observe it via Provider and mutations persist to [SharedPreferences].
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({bool initialAutoReadQuestions = defaultAutoReadQuestions})
    : _autoReadQuestions = initialAutoReadQuestions;

  static const bool defaultAutoReadQuestions = true;

  bool _autoReadQuestions;
  bool _loaded = false;

  /// Whether questions and their options A–D are read aloud automatically.
  bool get autoReadQuestions => _autoReadQuestions;

  /// Whether persisted settings have been loaded at least once.
  bool get isLoaded => _loaded;

  /// Loads persisted settings from [SharedPreferences].
  Future<void> loadSettings() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _autoReadQuestions =
        prefs.getBool(StorageKeys.autoReadQuestions) ??
        defaultAutoReadQuestions;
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
}

