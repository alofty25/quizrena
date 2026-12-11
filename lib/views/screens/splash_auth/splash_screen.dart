import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/splash_auth/login_screen.dart';
import 'package:quizrena/views/widgets/app_logo.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  static const Duration delay = Duration(seconds: 2);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(SplashScreen.delay, _goNext);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _goNext() {
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    final AuthSessionViewModel? authSession =
        Provider.of<AuthSessionViewModel?>(context, listen: false);
    final bool canEnterHome = authSession?.canAccessApp ?? false;
    final bool hasNamedRoutes =
        context.findAncestorWidgetOfExactType<MaterialApp>()?.onGenerateRoute !=
        null;

    if (hasNamedRoutes) {
      Navigator.of(context).pushNamedAndRemoveUntil<void>(
        canEnterHome ? AppRoutes.home : AppRoutes.login,
        (Route<dynamic> _) => false,
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, _, _) =>
            canEnterHome ? const HomeScreen() : const LoginScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.primary,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.elasticOut,
                builder: (context, value, child) =>
                    Transform.scale(scale: value, child: child),
                child: const AppLogo(radius: 56),
              ),
              const SizedBox(height: AppSpacing.md),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 20 * (1 - value)),
                    child: child,
                  ),
                ),
                child: Text(
                  'Quizrena',
                  style: textTheme.headlineLarge?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              // the loading animation (the theme's primary would be
              // invisible on this background, so use onPrimary)
              CircularProgressIndicator(color: colors.onPrimary),
            ],
          ),
        ),
      ),
    );
  }
}
