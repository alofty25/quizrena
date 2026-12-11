import 'package:flutter/widgets.dart';

import 'app_database.dart';

/// Locks the database while the app is in the background and unlocks it
/// when the app comes back, so the data is only on disk, encrypted, while
/// the app is inactive.
///
/// `inactive` and `hidden` are left alone: they also happen for a moment
/// when a dialog or the notification shade opens, and the app is still on
/// screen then.
class DatabaseLifecycle with WidgetsBindingObserver {
  DatabaseLifecycle(this.database);

  final AppDatabase database;

  void start() => WidgetsBinding.instance.addObserver(this);

  void stop() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        database.lock();
      case AppLifecycleState.resumed:
        database.unlock();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }
}
