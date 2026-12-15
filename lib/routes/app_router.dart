import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/sample_data/sample_questions.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/leaderboard_profile/leaderboard_profile_screen.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question_packs/question_packs_screen.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';
import 'package:quizrena/views/screens/splash_auth/forgot_password_screen.dart';
import 'package:quizrena/views/screens/splash_auth/login_screen.dart';
import 'package:quizrena/views/screens/splash_auth/register_screen.dart';
import 'package:quizrena/views/screens/splash_auth/splash_screen.dart';

/// Centralized router wiring all Quizrena screens, notification named routes,
/// and auth/guest route guards.
class AppRouter {
  const AppRouter({required this.authSession, required this.gameViewModel});

  final AuthSessionViewModel authSession;
  final GameViewModel gameViewModel;

  /// Generates a single initial route for [initialRoute] so deep links (e.g.
  /// `/challenge` or `/results` from notifications) do not secretly mount
  /// [SplashScreen] underneath the target route.
  List<Route<dynamic>> onGenerateInitialRoutes(String initialRoute) {
    return <Route<dynamic>>[onGenerateRoute(RouteSettings(name: initialRoute))];
  }

  /// Generates a guarded [Route] for every named route in [AppRoutes].
  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final String routeName = settings.name ?? AppRoutes.splash;
    final Object? args = settings.arguments;

    final GuardDecision decision = RouteGuards.evaluate(
      authStatus: authSession.status,
      routeName: routeName,
      arguments: args,
    );

    if (decision == GuardDecision.redirectToLogin) {
      return MaterialPageRoute<void>(
        settings: const RouteSettings(name: AppRoutes.login),
        builder: (_) =>
            LoginScreen(redirectRoute: routeName, redirectArguments: args),
      );
    }

    if (decision == GuardDecision.promptSignIn) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _SignInRequiredGateScreen(
          targetRoute: routeName,
          targetArguments: args,
        ),
      );
    }

    return switch (routeName) {
      AppRoutes.splash => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const SplashScreen(),
      ),

      AppRoutes.login => _buildLoginRoute(settings, args),

      AppRoutes.register => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const RegisterScreen(),
      ),

      AppRoutes.forgotPassword => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const ForgotPasswordScreen(),
      ),

      AppRoutes.home => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const HomeScreen(),
      ),

      AppRoutes.gameSetup => _buildGameSetupRoute(settings, args),

      AppRoutes.question => _buildQuestionRoute(settings, args),

      AppRoutes.results => _buildResultsRoute(settings, args),

      AppRoutes.leaderboardProfile => _buildLeaderboardProfileRoute(
        settings,
        args,
      ),

      AppRoutes.questionPacks => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const QuestionPacksScreen(),
      ),

      AppRoutes.challenge => _buildChallengeRoute(settings, args),

      AppRoutes.dailyChallenge => _buildDailyChallengeRoute(settings),

      // Unknown route fallback: always land on Home or Login (never a dead end).
      _ => MaterialPageRoute<void>(
        settings: RouteSettings(
          name: authSession.canAccessApp ? AppRoutes.home : AppRoutes.login,
        ),
        builder: (_) =>
            authSession.canAccessApp ? const HomeScreen() : const LoginScreen(),
      ),
    };
  }

  Route<void> _buildLoginRoute(RouteSettings settings, Object? args) {
    final LoginRouteArgs? loginArgs = args is LoginRouteArgs ? args : null;
    return PageRouteBuilder<void>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, _, _) => LoginScreen(
        redirectRoute: loginArgs?.redirectRoute,
        redirectArguments: loginArgs?.redirectArguments,
        showBack: loginArgs?.showBack ?? false,
      ),
      transitionsBuilder: (_, Animation<double> animation, _, Widget child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  Route<void> _buildGameSetupRoute(RouteSettings settings, Object? args) {
    final GameMode mode = args is GameSetupRouteArgs
        ? args.mode
        : GameMode.solo;
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => GameSetupScreen(mode: mode),
    );
  }

  Route<void> _buildQuestionRoute(RouteSettings settings, Object? args) {
    final QuestionRouteArgs? qArgs = args is QuestionRouteArgs ? args : null;
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => QuestionScreen(
        playerName: qArgs?.playerName ?? 'Player 1',
        initialQuestions: qArgs?.initialQuestions,
      ),
    );
  }

  Route<void> _buildResultsRoute(RouteSettings settings, Object? args) {
    if (args is ResultsRouteArgs) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => ResultsScreen(
          records: args.records,
          score: args.score,
          totalTimeSeconds: args.totalTimeSeconds,
          players: args.players,
          playerName: args.playerName,
          usedFiftyFifty: args.usedFiftyFifty,
          usedSkip: args.usedSkip,
          difficulty: args.difficulty,
        ),
      );
    }

    // Supports opening /results directly (e.g., from a notification).
    final List<MatchAnswerRecord> records =
        gameViewModel.answerRecords.isNotEmpty
        ? List<MatchAnswerRecord>.from(gameViewModel.answerRecords)
        : buildSampleRecords(5);
    final int score = gameViewModel.answerRecords.isNotEmpty
        ? gameViewModel.score
        : sampleScore(records);
    final int totalTime = gameViewModel.answerRecords.isNotEmpty
        ? gameViewModel.totalTimeTaken
        : sampleTotalTime(records);

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => ResultsScreen(
        records: records,
        score: score,
        totalTimeSeconds: totalTime,
      ),
    );
  }

  Route<void> _buildLeaderboardProfileRoute(
    RouteSettings settings,
    Object? args,
  ) {
    final LeaderboardProfileRouteArgs? lbArgs =
        args is LeaderboardProfileRouteArgs ? args : null;
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => LeaderboardProfileScreen(
        initialTab: lbArgs?.initialTab ?? 0,
        challengeBanner: lbArgs?.challengeBanner,
      ),
    );
  }

  Route<void> _buildChallengeRoute(RouteSettings settings, Object? args) {
    final ChallengeRouteArgs? challengeArgs = args is ChallengeRouteArgs
        ? args
        : null;
    final String? banner = challengeArgs?.score != null
        ? 'Challenge ready! Beat ${challengeArgs!.score} pts'
        : challengeArgs?.challengeId != null
        ? 'Opened challenge ${challengeArgs!.challengeId}'
        : null;

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => LeaderboardProfileScreen(
        initialTab: LeaderboardProfileScreen.challengesTabIndex,
        challengeBanner: banner,
      ),
    );
  }

  Route<void> _buildDailyChallengeRoute(RouteSettings settings) {
    final List<Question> dailyQuestions = buildSampleQuestions(
      count: 5,
      category: 'Daily Challenge',
    );
    gameViewModel.reset();
    gameViewModel.startGame(questions: dailyQuestions);

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => QuestionScreen(
        playerName: authSession.displayName ?? 'Player 1',
        initialQuestions: dailyQuestions,
      ),
    );
  }

  /// Helper that returns to [AppRoutes.home] without leaving dead-end stacks.
  static void goHome(BuildContext context) {
    final NavigatorState navigator = Navigator.of(context);
    final bool hasNamedRoutes =
        context.findAncestorWidgetOfExactType<MaterialApp>()?.onGenerateRoute !=
        null;
    if (!hasNamedRoutes) {
      navigator.popUntil((Route<dynamic> route) => route.isFirst);
      return;
    }

    bool reachedHome = false;
    navigator.popUntil((Route<dynamic> route) {
      if (route.settings.name == AppRoutes.home) {
        reachedHome = true;
        return true;
      }
      return route.isFirst;
    });

    if (!reachedHome) {
      navigator.pushNamedAndRemoveUntil<void>(
        AppRoutes.home,
        (Route<dynamic> _) => false,
      );
    }
  }
}

/// Fallback gate shown if a guest navigates directly to an account-only named
/// route (for instance via a notification deep-link). Always provides a clear
/// path to Sign in or back to Home (no dead ends).
class _SignInRequiredGateScreen extends StatelessWidget {
  const _SignInRequiredGateScreen({
    required this.targetRoute,
    this.targetArguments,
  });

  final String targetRoute;
  final Object? targetArguments;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account required'),
        leading: IconButton(
          tooltip: 'Back to Home',
          icon: const Icon(Icons.home_outlined),
          onPressed: () => AppRouter.goHome(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: AppSpacing.pagePadding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 56,
                    color: colors.primary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Sign in required', style: textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Sign in or create an account to access this feature.',
                    style: textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(context).pushReplacementNamed(
                        AppRoutes.login,
                        arguments: LoginRouteArgs(
                          redirectRoute: targetRoute,
                          redirectArguments: targetArguments,
                          showBack: true,
                        ),
                      );
                    },
                    child: const Text('Sign in'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: () => AppRouter.goHome(context),
                    child: const Text('Back to Home'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
