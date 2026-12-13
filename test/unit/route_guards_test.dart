import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';

void main() {
  group('RouteGuards.accessFor', () {
    test('marks splash and auth routes as public', () {
      expect(RouteGuards.accessFor(AppRoutes.splash), RouteAccess.public);
      expect(RouteGuards.accessFor(AppRoutes.login), RouteAccess.public);
      expect(RouteGuards.accessFor(AppRoutes.register), RouteAccess.public);
      expect(
        RouteGuards.accessFor(AppRoutes.forgotPassword),
        RouteAccess.public,
      );
    });

    test('marks local play flow as guest-allowed', () {
      expect(RouteGuards.accessFor(AppRoutes.home), RouteAccess.guestAllowed);
      expect(
        RouteGuards.accessFor(
          AppRoutes.gameSetup,
          arguments: const GameSetupRouteArgs(mode: GameMode.solo),
        ),
        RouteAccess.guestAllowed,
      );
      expect(
        RouteGuards.accessFor(
          AppRoutes.gameSetup,
          arguments: const GameSetupRouteArgs(mode: GameMode.passAndPlay),
        ),
        RouteAccess.guestAllowed,
      );
      expect(
        RouteGuards.accessFor(AppRoutes.question),
        RouteAccess.guestAllowed,
      );
      expect(
        RouteGuards.accessFor(AppRoutes.results),
        RouteAccess.guestAllowed,
      );
    });

    test('marks account-only features and notification targets accurately', () {
      expect(
        RouteGuards.accessFor(AppRoutes.leaderboardProfile),
        RouteAccess.accountOnly,
      );
      expect(
        RouteGuards.accessFor(AppRoutes.questionPacks),
        RouteAccess.accountOnly,
      );
      expect(
        RouteGuards.accessFor(AppRoutes.challenge),
        RouteAccess.accountOnly,
      );
      expect(
        RouteGuards.accessFor(AppRoutes.dailyChallenge),
        RouteAccess.accountOnly,
      );
      expect(
        RouteGuards.accessFor(
          AppRoutes.gameSetup,
          arguments: const GameSetupRouteArgs(mode: GameMode.challengeFriend),
        ),
        RouteAccess.accountOnly,
      );
      expect(
        RouteGuards.accessFor(
          AppRoutes.gameSetup,
          arguments: const GameSetupRouteArgs(mode: GameMode.customPack),
        ),
        RouteAccess.accountOnly,
      );
    });
  });

  group('RouteGuards.evaluate', () {
    test('redirects signed-out users to Login on non-public routes', () {
      for (final String route in <String>[
        AppRoutes.home,
        AppRoutes.gameSetup,
        AppRoutes.question,
        AppRoutes.results,
        AppRoutes.leaderboardProfile,
        AppRoutes.questionPacks,
        AppRoutes.challenge,
        AppRoutes.dailyChallenge,
      ]) {
        expect(
          RouteGuards.evaluate(
            authStatus: AuthStatus.signedOut,
            routeName: route,
          ),
          GuardDecision.redirectToLogin,
          reason: 'Expected signedOut on $route to redirect to login',
        );
      }

      expect(
        RouteGuards.evaluate(
          authStatus: AuthStatus.signedOut,
          routeName: AppRoutes.login,
        ),
        GuardDecision.allow,
      );
    });

    test('allows guests on solo/local play and prompts on account-only', () {
      expect(
        RouteGuards.evaluate(
          authStatus: AuthStatus.guest,
          routeName: AppRoutes.home,
        ),
        GuardDecision.allow,
      );
      expect(
        RouteGuards.evaluate(
          authStatus: AuthStatus.guest,
          routeName: AppRoutes.gameSetup,
          arguments: const GameSetupRouteArgs(mode: GameMode.solo),
        ),
        GuardDecision.allow,
      );
      expect(
        RouteGuards.evaluate(
          authStatus: AuthStatus.guest,
          routeName: AppRoutes.question,
        ),
        GuardDecision.allow,
      );
      expect(
        RouteGuards.evaluate(
          authStatus: AuthStatus.guest,
          routeName: AppRoutes.results,
        ),
        GuardDecision.allow,
      );

      for (final String route in <String>[
        AppRoutes.leaderboardProfile,
        AppRoutes.questionPacks,
        AppRoutes.challenge,
        AppRoutes.dailyChallenge,
      ]) {
        expect(
          RouteGuards.evaluate(authStatus: AuthStatus.guest, routeName: route),
          GuardDecision.promptSignIn,
          reason: 'Expected guest on $route to be prompted to sign in',
        );
      }
    });

    test('allows authenticated users on every route', () {
      for (final String route in <String>[
        AppRoutes.splash,
        AppRoutes.home,
        AppRoutes.gameSetup,
        AppRoutes.question,
        AppRoutes.results,
        AppRoutes.leaderboardProfile,
        AppRoutes.questionPacks,
        AppRoutes.challenge,
        AppRoutes.dailyChallenge,
      ]) {
        expect(
          RouteGuards.evaluate(
            authStatus: AuthStatus.authenticated,
            routeName: route,
          ),
          GuardDecision.allow,
          reason: 'Expected authenticated user on $route to be allowed',
        );
      }
    });
  });
}
