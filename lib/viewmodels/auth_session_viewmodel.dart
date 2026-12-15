import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Authentication state for navigation and route guards.
enum AuthStatus {
  /// No active account or guest session; user must go through Auth.
  signedOut,

  /// Playing locally without an account (solo & pass-and-play allowed;
  /// account-only features prompt to sign in).
  guest,

  /// Signed in with a Firebase account; full access to all screens.
  authenticated,
}

/// Holds the active authentication/guest session state so [AppRouter] and
/// [RouteGuards] can guard routes reactively and deterministically in tests.
class AuthSessionViewModel extends ChangeNotifier {
  AuthSessionViewModel({
    AuthStatus initialStatus = AuthStatus.signedOut,
    String? initialUserId,
    String? initialDisplayName,
    this.listenToFirebase = false,
  }) : _status = initialStatus,
       _userId = initialUserId,
       _displayName = initialDisplayName {
    if (listenToFirebase) {
      _syncFromFirebaseUser(FirebaseAuth.instance.currentUser);
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
        _onFirebaseUserChanged,
      );
    }
  }

  final bool listenToFirebase;
  StreamSubscription<User?>? _authSubscription;

  AuthStatus _status;
  String? _userId;
  String? _displayName;

  /// Current session state (`signedOut`, `guest`, or `authenticated`).
  AuthStatus get status => _status;

  /// Active user identifier (Firebase UID or local guest id), if available.
  String? get userId => _userId;

  /// Whether the user has not signed in or chosen guest mode yet.
  bool get isSignedOut => _status == AuthStatus.signedOut;

  /// Whether the user is playing in guest mode.
  bool get isGuest => _status == AuthStatus.guest;

  /// Whether the user is signed in to an account.
  bool get isAuthenticated => _status == AuthStatus.authenticated;

  /// Whether the user can enter the main app shell (authenticated or guest).
  bool get canAccessApp => isGuest || isAuthenticated;

  /// Display name or email for the active user, if available.
  String? get displayName => _displayName;

  /// Enters guest mode so the player can access local play without signing in.
  void continueAsGuest() {
    if (_status == AuthStatus.guest) return;
    _status = AuthStatus.guest;
    _userId ??= 'guest-local';
    _displayName = 'Guest';
    notifyListeners();
  }

  /// Marks the session as signed in.
  void markAuthenticated({String? userId, String? displayName}) {
    _status = AuthStatus.authenticated;
    if (userId != null && userId.trim().isNotEmpty) {
      _userId = userId.trim();
    }
    if (displayName != null && displayName.trim().isNotEmpty) {
      _displayName = displayName.trim();
    }
    notifyListeners();
  }

  /// Clears the active session and signs out of Firebase when connected.
  Future<void> signOut() async {
    if (listenToFirebase) {
      await FirebaseAuth.instance.signOut();
    }
    _status = AuthStatus.signedOut;
    _userId = null;
    _displayName = null;
    notifyListeners();
  }

  void _syncFromFirebaseUser(User? user) {
    if (user != null) {
      _status = AuthStatus.authenticated;
      _userId = user.uid;
      _displayName = user.displayName ?? user.email;
    }
  }

  void _onFirebaseUserChanged(User? user) {
    if (user != null) {
      _status = AuthStatus.authenticated;
      _userId = user.uid;
      _displayName = user.displayName ?? user.email;
      notifyListeners();
    } else if (_status == AuthStatus.authenticated) {
      _status = AuthStatus.signedOut;
      _userId = null;
      _displayName = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
