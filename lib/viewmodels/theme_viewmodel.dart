import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/storage_keys.dart';

/// ViewModel that owns the app's [ThemeMode].
///
/// Views observe it via Provider. The selection is persisted to
/// SharedPreferences so the chosen mode is restored on the next launch.
class ThemeViewModel extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  bool _loaded = false;

  /// Currently selected theme mode. Defaults to [ThemeMode.system] until
  /// [loadTheme] restores the persisted value.
  ThemeMode get themeMode => _themeMode;

  /// Whether the persisted value has been loaded at least once.
  bool get isLoaded => _loaded;

  /// Loads the persisted theme mode.
  ///
  /// Call (and await) this before `runApp()` so the first frame already
  /// uses the saved mode — avoids a light/dark flash on startup.
  Future<void> loadTheme() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? stored = prefs.getString(StorageKeys.themeMode);
    _themeMode = _modeFromStored(stored) ?? ThemeMode.system;
    _loaded = true;
    notifyListeners();
  }

  /// Alias for [loadTheme].
  Future<void> init() => loadTheme();

  /// Updates the theme mode, notifies listeners immediately and persists
  /// the choice locally.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) {
      return;
    }
    _themeMode = mode;
    notifyListeners();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(StorageKeys.themeMode, mode.name);
  }

  /// Convenience helper: flips between [ThemeMode.light] and
  /// [ThemeMode.dark].
  Future<void> toggleLightDark() {
    return setThemeMode(
      _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  /// Convenience helper: cycles system → light → dark → system.
  Future<void> cycleThemeMode() {
    const List<ThemeMode> order = <ThemeMode>[
      ThemeMode.system,
      ThemeMode.light,
      ThemeMode.dark,
    ];
    final int next = (order.indexOf(_themeMode) + 1) % order.length;
    return setThemeMode(order[next]);
  }

  static ThemeMode? _modeFromStored(String? value) {
    if (value == null) {
      return null;
    }
    for (final ThemeMode mode in ThemeMode.values) {
      if (mode.name == value) {
        return mode;
      }
    }
    return null;
  }
}
