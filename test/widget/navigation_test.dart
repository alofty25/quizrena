import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/main.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/leaderboard_profile/leaderboard_profile_screen.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question_packs/question_packs_screen.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/splash_auth/forgot_password_screen.dart';
import 'package:quizrena/views/screens/splash_auth/login_screen.dart';
import 'package:quizrena/views/screens/splash_auth/register_screen.dart';
import 'package:quizrena/views/screens/splash_auth/splash_screen.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  AuthStatus authStatus = AuthStatus.signedOut,
  String initialRoute = AppRoutes.splash,
  AuthSessionViewModel? authSession,
  GameViewModel? gameViewModel,
}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final ThemeViewModel theme = ThemeViewModel();
  final AuthSessionViewModel session =
      authSession ?? AuthSessionViewModel(initialStatus: authStatus);
  final GameViewModel game =
      gameViewModel ?? GameViewModel(enableAutoTimer: false);

  if (authSession == null) {
    addTearDown(session.dispose);
  }
  if (gameViewModel == null) {
    addTearDown(game.dispose);
  }
  addTearDown(theme.dispose);

  await tester.pumpWidget(
    QuizrenaApp(
      themeViewModel: theme,
      authSession: session,
      gameViewModel: game,
      initialRoute: initialRoute,
    ),
  );
}

void main() {
  group('Splash & Auth routing', () {
    testWidgets('splash moves to login after two seconds when signed out', (
      tester,
    ) async {
      await _pumpApp(tester, authStatus: AuthStatus.signedOut);
      expect(find.byType(LoginScreen), findsNothing);

      await tester.pump(SplashScreen.delay);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsNothing);
    });

    testWidgets('splash moves straight to home when already authenticated', (
      tester,
    ) async {
      await _pumpApp(tester, authStatus: AuthStatus.authenticated);

      await tester.pump(SplashScreen.delay);
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('empty login shows validation errors', (tester) async {
      await _pumpApp(tester, initialRoute: AppRoutes.login);

      await tester.tap(find.text('Log in'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets('login navigates to register and forgot password', (
      tester,
    ) async {
      await _pumpApp(tester, initialRoute: AppRoutes.login);

      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScreen), findsOneWidget);

      await tester.tap(find.text('Already have an account? Log in'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    });

    testWidgets('continue as guest sets guest session and opens home', (
      tester,
    ) async {
      final AuthSessionViewModel session = AuthSessionViewModel();
      addTearDown(session.dispose);

      await _pumpApp(
        tester,
        authSession: session,
        initialRoute: AppRoutes.login,
      );

      await tester.tap(find.text('Continue as guest'));
      await tester.pumpAndSettle();

      expect(session.isGuest, isTrue);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });
  });

  group('Guest & Auth route guards', () {
    testWidgets('guest can reach Solo and Pass & Play game setup', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        authStatus: AuthStatus.guest,
        initialRoute: AppRoutes.home,
      );

      await tester.tap(find.text('Pass & Play'));
      await tester.pumpAndSettle();

      expect(find.byType(GameSetupScreen), findsOneWidget);
    });

    testWidgets(
      'guest is prompted to sign in for account-only features and can open Login',
      (tester) async {
        await _pumpApp(
          tester,
          authStatus: AuthStatus.guest,
          initialRoute: AppRoutes.home,
        );

        await tester.tap(find.text('Leaderboards & Profile'));
        await tester.pumpAndSettle();

        expect(find.text('Sign in required'), findsOneWidget);
        expect(find.byType(LeaderboardProfileScreen), findsNothing);

        await tester.tap(find.text('Not now'));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.tap(find.text('Question Packs'));
        await tester.pumpAndSettle();
        expect(find.text('Sign in required'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      'authenticated user can open Leaderboards, Question Packs, and Daily Challenge',
      (tester) async {
        await _pumpApp(
          tester,
          authStatus: AuthStatus.authenticated,
          initialRoute: AppRoutes.home,
        );

        await tester.tap(find.text('Leaderboards & Profile'));
        await tester.pumpAndSettle();
        expect(find.byType(LeaderboardProfileScreen), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.tap(find.text('Question Packs'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionPacksScreen), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.tap(find.text('Play'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionScreen), findsOneWidget);
        expect(find.text('Question 1 of 5'), findsOneWidget);
      },
    );
  });

  group('Game flow, back confirmation, and Results -> Challenge', () {
    testWidgets('game setup starts a session and opens question screen', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        authStatus: AuthStatus.guest,
        initialRoute: AppRoutes.gameSetup,
      );

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      expect(find.byType(QuestionScreen), findsOneWidget);
      expect(find.text('Question 1 of 10'), findsOneWidget);
    });

    testWidgets(
      'leaving an active game prompts for confirmation and pauses/resumes timer',
      (tester) async {
        final GameViewModel game = GameViewModel(enableAutoTimer: false);
        addTearDown(game.dispose);

        await _pumpApp(
          tester,
          authStatus: AuthStatus.guest,
          gameViewModel: game,
          initialRoute: AppRoutes.home,
        );

        await tester.tap(find.text('Solo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionScreen), findsOneWidget);

        // Tap header close button -> confirmation dialog appears & timer pauses.
        await tester.tap(find.byTooltip('Quit game'));
        await tester.pumpAndSettle();
        expect(find.text('Leave game?'), findsOneWidget);
        expect(game.isPaused, isTrue);

        // Cancel -> stay on QuestionScreen and resume timer.
        await tester.tap(find.text('Keep playing'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionScreen), findsOneWidget);
        expect(game.isPaused, isFalse);

        // Confirm leave -> returns to previous screen cleanly.
        await tester.tap(find.byTooltip('Quit game'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Leave'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionScreen), findsNothing);
        expect(find.byType(GameSetupScreen), findsOneWidget);
      },
    );

    testWidgets(
      'question opens results on final answer, Play again restarts, and Send as challenge opens Challenges tab',
      (tester) async {
        await _pumpApp(
          tester,
          authStatus: AuthStatus.authenticated,
          initialRoute: AppRoutes.question,
        );
        await tester.pump();
        expect(find.text('Submit answer'), findsNothing);

        await tester.tap(find.text('Saturn'));
        await tester.pump();
        expect(find.text('Submit answer'), findsOneWidget);

        await tester.tap(find.text('Saturn'));
        await tester.pumpAndSettle();

        expect(find.byType(ResultsScreen), findsOneWidget);
        expect(find.text('150'), findsOneWidget);

        // Send as challenge navigates to Challenges tab on LeaderboardProfileScreen.
        await tester.tap(find.text('Send as challenge'));
        await tester.pumpAndSettle();
        expect(find.byType(LeaderboardProfileScreen), findsOneWidget);
        expect(find.text('Challenge ready! Beat 150 pts'), findsOneWidget);

        // Back returns to Results, Play again restarts match.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(ResultsScreen), findsOneWidget);

        await tester.tap(find.text('Play again'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionScreen), findsOneWidget);
        expect(find.text('0 pts'), findsOneWidget);
      },
    );
  });

  group('Notification named routes & no dead ends', () {
    testWidgets('signed-out deep link to /challenge redirects to Login', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        authStatus: AuthStatus.signedOut,
        initialRoute: AppRoutes.challenge,
      );

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(LeaderboardProfileScreen), findsNothing);
    });

    testWidgets(
      'deep link to /challenge opens Challenges tab and can return to Home',
      (tester) async {
        await _pumpApp(
          tester,
          authStatus: AuthStatus.authenticated,
          initialRoute: AppRoutes.challenge,
        );

        expect(find.byType(LeaderboardProfileScreen), findsOneWidget);
        expect(find.text('Sent'), findsOneWidget);

        await tester.tap(find.byTooltip('Back to Home'));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'deep link to /results opens ResultsScreen and Home button returns to Home',
      (tester) async {
        await _pumpApp(
          tester,
          authStatus: AuthStatus.authenticated,
          initialRoute: AppRoutes.results,
        );
        await tester.pumpAndSettle();

        expect(find.byType(ResultsScreen), findsOneWidget);

        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );

    testWidgets(
      'deep link to /daily-challenge starts Daily Challenge match for authenticated user',
      (tester) async {
        await _pumpApp(
          tester,
          authStatus: AuthStatus.authenticated,
          initialRoute: AppRoutes.dailyChallenge,
        );
        await tester.pump();

        expect(find.byType(QuestionScreen), findsOneWidget);
        expect(find.text('Question 1 of 5'), findsOneWidget);
      },
    );
  });
}
