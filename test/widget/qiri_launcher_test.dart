import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/services/auth_session.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/repositories/chat_repository.dart';
import 'package:quizrena/views/screens/splash_auth/login_screen.dart';
import 'package:quizrena/views/screens/support_chat/support_chat_screen.dart';
import 'package:quizrena/views/widgets/qiri_launcher.dart';

class _FakeAuth implements AuthSession {
  _FakeAuth(this.isLoggedIn);

  @override
  bool isLoggedIn;

  @override
  Future<void> signOut() async => isLoggedIn = false;
}

void main() {
  Widget buildHome({required bool loggedIn}) {
    return MultiProvider(
      providers: [
        Provider<AuthSession?>.value(value: _FakeAuth(loggedIn)),
        Provider<ChatRepository?>.value(value: null),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: Center(child: QiriLauncher())),
      ),
    );
  }

  double qiriX(WidgetTester tester) {
    return tester
        .getTopLeft(
          find.descendant(
            of: find.byType(QiriLauncher),
            matching: find.byType(Image),
          ),
        )
        .dx;
  }

  testWidgets('a guest gets a gentle "no" shake, not the chat', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildHome(loggedIn: false));
    await tester.pumpAndSettle();
    final double restX = qiriX(tester);

    await tester.tap(find.byType(QiriLauncher));
    double furthest = 0;
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final double moved = (qiriX(tester) - restX).abs();
      furthest = moved > furthest ? moved : furthest;
    }
    await tester.pumpAndSettle();

    expect(furthest, greaterThan(1));
    expect(furthest, lessThanOrEqualTo(6));
    expect(qiriX(tester), closeTo(restX, 0.01));
    expect(find.byType(SupportChatScreen), findsNothing);
  });

  testWidgets('a logged-in player opens the chat', (WidgetTester tester) async {
    await tester.pumpWidget(buildHome(loggedIn: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(QiriLauncher));
    await tester.pumpAndSettle();

    expect(find.byType(SupportChatScreen), findsOneWidget);
  });

  testWidgets('continuing as guest forgets an earlier login', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final _FakeAuth auth = _FakeAuth(true);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthSession?>.value(value: auth),
          Provider<ChatRepository?>.value(value: null),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const LoginScreen(),
        ),
      ),
    );

    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();
    expect(auth.isLoggedIn, isFalse);

    await tester.tap(find.byType(QiriLauncher));
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsNothing);
  });
}
