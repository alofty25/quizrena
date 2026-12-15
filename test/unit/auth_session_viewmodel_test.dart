import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';

void main() {
  test('the nickname is null when only the email is known', () {
    final AuthSessionViewModel session = AuthSessionViewModel();

    session.markAuthenticated(userId: 'uid-1', displayName: 'a@example.com');

    expect(session.displayName, 'a@example.com');
    expect(session.nickname, isNull);
  });

  test('keeps the nickname until the player signs out', () async {
    final AuthSessionViewModel session = AuthSessionViewModel();

    session.markAuthenticated(
      userId: 'uid-1',
      displayName: 'Mona',
      nickname: ' Mona ',
    );
    expect(session.nickname, 'Mona');

    await session.signOut();
    expect(session.nickname, isNull);
  });

  test('a guest has no nickname', () {
    final AuthSessionViewModel session = AuthSessionViewModel()
      ..markAuthenticated(userId: 'uid-1', nickname: 'Mona')
      ..continueAsGuest();

    expect(session.nickname, isNull);
  });
}
