import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question_packs/question_packs_screen.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/splash_auth/login_screen.dart';
import 'package:quizrena/views/screens/splash_auth/splash_screen.dart';

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => ThemeViewModel(),
      child: MaterialApp(theme: AppTheme.lightTheme, home: home),
    ),
  );
}

void main() {
  testWidgets('splash moves to login after two seconds', (tester) async {
    await _pump(tester, const SplashScreen());
    expect(find.byType(LoginScreen), findsNothing);

    await tester.pump(SplashScreen.delay);
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('"Continue as guest" goes to home', (tester) async {
    await _pump(tester, const LoginScreen());

    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  // "Log in" now signs in with Firebase, so with empty fields it must stop
  // at form validation and stay on the login screen.
  testWidgets('"Log in" with empty fields shows validation errors', (
    tester,
  ) async {
    await _pump(tester, const LoginScreen());

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('home game mode cards open game setup', (tester) async {
    await _pump(tester, const HomeScreen());

    await tester.tap(find.text('Pass & Play'));
    await tester.pumpAndSettle();

    expect(find.byType(GameSetupScreen), findsOneWidget);
  });

  testWidgets('home opens question packs', (tester) async {
    await _pump(tester, const HomeScreen());

    await tester.tap(find.text('Question Packs'));
    await tester.pumpAndSettle();

    expect(find.byType(QuestionPacksScreen), findsOneWidget);
  });

  testWidgets('question opens results once the answer is revealed', (
    tester,
  ) async {
    await _pump(tester, const QuestionScreen());
    expect(find.text('See results'), findsNothing);

    await tester.tap(find.text('Saturn'));
    await tester.pump();
    await tester.tap(find.text('Saturn'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('See results'));
    await tester.pumpAndSettle();

    expect(find.byType(ResultsScreen), findsOneWidget);
  });
}
