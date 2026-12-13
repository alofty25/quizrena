import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';

/// Access level required to enter a route.
enum RouteAccess {
  /// Always reachable (Splash, Login, Register, Forgot Password).
  public,

  /// Reachable by guests and signed-in users; signed-out users go to Login.
  guestAllowed,

  /// Requires a signed-in account; guests are prompted to sign in and
  /// signed-out users are redirected to Login.
  accountOnly,
}

/// Decision returned by [RouteGuards.evaluate] for a navigation attempt.
enum GuardDecision {
  /// Proceed to the target route.
  allow,

  /// User is signed out: redirect to [AppRoutes.login].
  redirectToLogin,

  /// User is a guest attempting an account-only feature: prompt to sign in.
  promptSignIn,
}

/// Pure route-guard rules plus UI helpers for enforcing auth and guest access
/// across Quizrena's navigation graph.
abstract final class RouteGuards {
  /// Classifies the [RouteAccess] level of [routeName] and its [arguments].
  static RouteAccess accessFor(String? routeName, {Object? arguments}) {
    switch (routeName) {
      case AppRoutes.splash:
      case AppRoutes.login:
      case AppRoutes.register:
      case AppRoutes.forgotPassword:
        return RouteAccess.public;

      case AppRoutes.home:
      case AppRoutes.question:
      case AppRoutes.results:
        return RouteAccess.guestAllowed;

      case AppRoutes.gameSetup:
        final GameMode mode = arguments is GameSetupRouteArgs
            ? arguments.mode
            : GameMode.solo;
        return switch (mode) {
          GameMode.solo || GameMode.passAndPlay => RouteAccess.guestAllowed,
          GameMode.challengeFriend ||
          GameMode.customPack => RouteAccess.accountOnly,
        };

      case AppRoutes.leaderboardProfile:
      case AppRoutes.questionPacks:
      case AppRoutes.challenge:
      case AppRoutes.dailyChallenge:
        return RouteAccess.accountOnly;

      default:
        return RouteAccess.guestAllowed;
    }
  }

  /// Evaluates whether a user with [authStatus] can navigate to [routeName].
  static GuardDecision evaluate({
    required AuthStatus authStatus,
    required String? routeName,
    Object? arguments,
  }) {
    final RouteAccess access = accessFor(routeName, arguments: arguments);
    switch (access) {
      case RouteAccess.public:
        return GuardDecision.allow;

      case RouteAccess.guestAllowed:
        return authStatus == AuthStatus.signedOut
            ? GuardDecision.redirectToLogin
            : GuardDecision.allow;

      case RouteAccess.accountOnly:
        return switch (authStatus) {
          AuthStatus.authenticated => GuardDecision.allow,
          AuthStatus.guest => GuardDecision.promptSignIn,
          AuthStatus.signedOut => GuardDecision.redirectToLogin,
        };
    }
  }

  /// Navigates to [routeName] if allowed by the current [AuthSessionViewModel].
  ///
  /// - If [GuardDecision.promptSignIn] (guest on an account-only feature),
  ///   displays a sign-in prompt dialog allowing the guest to either open
  ///   [AppRoutes.login] or stay on the current screen.
  /// - If [GuardDecision.redirectToLogin] (signed out), navigates to
  ///   [AppRoutes.login] with the target route stored for post-login redirect.
  static Future<void> navigateGuarded(
    BuildContext context,
    String routeName, {
    Object? arguments,
    bool replace = false,
    String? featureName,
    WidgetBuilder? fallbackBuilder,
  }) async {
    final AuthSessionViewModel? authSession =
        Provider.of<AuthSessionViewModel?>(context, listen: false);
    final AuthStatus status = authSession?.status ?? AuthStatus.authenticated;

    final GuardDecision decision = evaluate(
      authStatus: status,
      routeName: routeName,
      arguments: arguments,
    );

    if (decision == GuardDecision.promptSignIn) {
      final bool? wantsSignIn = await showSignInPromptDialog(
        context,
        featureName: featureName,
      );
      if (wantsSignIn == true && context.mounted) {
        await _pushNamed(
          context,
          AppRoutes.login,
          arguments: LoginRouteArgs(
            redirectRoute: routeName,
            redirectArguments: arguments,
            showBack: true,
          ),
        );
      }
      return;
    }

    if (decision == GuardDecision.redirectToLogin) {
      await _pushNamed(
        context,
        AppRoutes.login,
        arguments: LoginRouteArgs(
          redirectRoute: routeName,
          redirectArguments: arguments,
        ),
      );
      return;
    }

    await _pushNamed(
      context,
      routeName,
      arguments: arguments,
      replace: replace,
      fallbackBuilder: fallbackBuilder,
    );
  }

  /// Shows a Material 3 dialog inviting a guest player to sign in to unlock
  /// an account-only feature.
  static Future<bool?> showSignInPromptDialog(
    BuildContext context, {
    String? featureName,
  }) {
    final String label = (featureName == null || featureName.trim().isEmpty)
        ? 'this feature'
        : featureName;
    return showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.lock_outline_rounded),
          title: const Text('Sign in required'),
          content: Text(
            'Sign in or create an account to use $label. '
            'Guests can play Solo and Pass & Play matches anytime.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Sign in'),
            ),
          ],
        );
      },
    );
  }

  static Future<void> _pushNamed(
    BuildContext context,
    String routeName, {
    Object? arguments,
    bool replace = false,
    WidgetBuilder? fallbackBuilder,
  }) {
    final NavigatorState navigator = Navigator.of(context);
    final bool hasNamedRoutes =
        context.findAncestorWidgetOfExactType<MaterialApp>()?.onGenerateRoute !=
        null;

    if (!hasNamedRoutes && fallbackBuilder != null) {
      final MaterialPageRoute<void> route = MaterialPageRoute<void>(
        settings: RouteSettings(name: routeName, arguments: arguments),
        builder: fallbackBuilder,
      );
      return replace
          ? navigator.pushReplacement<void, void>(route)
          : navigator.push<void>(route);
    }

    return replace
        ? navigator.pushReplacementNamed<void, void>(
            routeName,
            arguments: arguments,
          )
        : navigator.pushNamed<void>(routeName, arguments: arguments);
  }
}
