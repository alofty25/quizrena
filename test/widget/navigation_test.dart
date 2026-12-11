import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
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
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeViewModel()),
        ChangeNotifierProvider(
          create: (_) => GameViewModel(enableAutoTimer: false),
        ),
      ],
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

  testWidgets('empty login shows validation errors', (tester) async {
    await _pump(tester, const LoginScreen());

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
  });

  testWidgets('continue as guest goes to home', (tester) async {
    await _pump(tester, const LoginScreen());

    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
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

  testWidgets('game setup starts a session and opens question screen', (
    tester,
  ) async {
    await _pump(tester, const GameSetupScreen());

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.byType(QuestionScreen), findsOneWidget);
    expect(find.text('Question 1 of 10'), findsOneWidget);
  });

  testWidgets(
    'question opens results on final answer and Play again restarts the match',
    (tester) async {
      await _pump(tester, const QuestionScreen());
      await tester.pump();
      expect(find.text('Submit answer'), findsNothing);

      await tester.tap(find.text('Saturn'));
      await tester.pump();
      expect(find.text('Submit answer'), findsOneWidget);

      await tester.tap(find.text('Saturn'));
      await tester.pumpAndSettle();

      expect(find.byType(ResultsScreen), findsOneWidget);
      expect(find.text('150'), findsOneWidget);

      await tester.tap(find.text('Play again'));
      await tester.pumpAndSettle();

      expect(find.byType(QuestionScreen), findsOneWidget);
      expect(find.text('0 pts'), findsOneWidget);
    },
  );
}
