import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:quizrena/core/services/connectivity_service.dart';
import 'package:quizrena/data/repositories/score_sync_repository.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';

/// Decides when queued scores are uploaded and tells the UI how many wait.
///
/// After [start] it syncs on its own: on app start, login, app resume and
/// when the connection returns. A timer retries failed scores. The Results
/// screen calls [sync] after saving a match.
class SyncViewModel extends ChangeNotifier with WidgetsBindingObserver {
  SyncViewModel({
    required this._repository,
    required this._connectivity,
    required this._session,
  });

  final ScoreSyncRepository _repository;
  final ConnectivityService _connectivity;
  final AuthSessionViewModel _session;

  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _retryTimer;
  String? _uid;
  int _waitingCount = 0;
  bool _isUploading = false;
  bool _disposed = false;

  Future<void>? _running;
  bool _runAgain = false;
  bool _ignoreWaitNext = false;

  /// The signed-in player's scores that are not uploaded yet.
  int get waitingCount => _waitingCount;

  bool get isUploading => _isUploading;

  Future<void> start() {
    _uid = _signedInUid;
    _session.addListener(_onSessionChanged);
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = _connectivity.onlineChanges.listen((online) {
      if (online) {
        retryNow();
      }
    });
    return sync();
  }

  /// Uploads now, also the scores that are waiting for their next try.
  Future<void> retryNow() => sync(ignoreWait: true);

  /// Uploads the scores that are due. Only one run at a time: a call during
  /// a run makes it go once more, so a score saved meanwhile is not missed.
  Future<void> sync({bool ignoreWait = false}) {
    _runAgain = true;
    _ignoreWaitNext = _ignoreWaitNext || ignoreWait;
    return _running ??= _run();
  }

  Future<void> _run() async {
    while (_runAgain && !_disposed) {
      final bool ignoreWait = _ignoreWaitNext;
      _runAgain = false;
      _ignoreWaitNext = false;
      try {
        await _syncOnce(ignoreWait);
      } on Object catch (error) {
        // Mostly the database, locked because the app went to the background.
        // The scores are still queued and the next resume syncs again.
        debugPrint('Sync stopped: $error');
      }
      _setUploading(false);
    }
    _running = null;
  }

  Future<void> _syncOnce(bool ignoreWait) async {
    _retryTimer?.cancel();
    await _repository.ready();

    final String? uid = _signedInUid;
    if (uid == null) {
      _setWaiting(0);
      return;
    }
    _setWaiting(await _repository.countWaiting(uid));

    final Duration? wait = await _repository.timeUntilNext(uid);
    if (wait == null) {
      return;
    }
    if (wait > Duration.zero && !ignoreWait) {
      _retryIn(wait);
      return;
    }
    // Offline: no try is used up, the connection listener starts the next run
    if (!await _connectivity.isOnline()) {
      return;
    }

    _setUploading(true);
    await _repository.uploadWaiting(
      uid,
      nickname: _session.nickname,
      ignoreWait: ignoreWait,
    );

    if (uid != _signedInUid) {
      return;
    }
    _setWaiting(await _repository.countWaiting(uid));
    final Duration? next = await _repository.timeUntilNext(uid);
    if (next != null) {
      _retryIn(next);
    }
  }

  String? get _signedInUid => _session.isAuthenticated ? _session.userId : null;

  void _onSessionChanged() {
    final String? uid = _signedInUid;
    if (uid != _uid) {
      _uid = uid;
      sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      sync();
    } else if (state == AppLifecycleState.paused) {
      // The database is locked in the background
      _retryTimer?.cancel();
    }
  }

  void _retryIn(Duration wait) {
    _retryTimer?.cancel();
    if (!_disposed) {
      _retryTimer = Timer(wait, sync);
    }
  }

  void _setWaiting(int count) {
    if (count != _waitingCount && !_disposed) {
      _waitingCount = count;
      notifyListeners();
    }
  }

  void _setUploading(bool value) {
    if (value != _isUploading && !_disposed) {
      _isUploading = value;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
    _session.removeListener(_onSessionChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
