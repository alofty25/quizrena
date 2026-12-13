import 'package:firebase_auth/firebase_auth.dart';

/// Tells whether someone is logged in. Guests are not.
abstract class AuthSession {
  bool get isLoggedIn;

  /// Forgets the saved login, so the app treats the player as a guest.
  Future<void> signOut();
}

class FirebaseAuthSession implements AuthSession {
  const FirebaseAuthSession();

  @override
  bool get isLoggedIn => FirebaseAuth.instance.currentUser != null;

  @override
  Future<void> signOut() => FirebaseAuth.instance.signOut();
}
