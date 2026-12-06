import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/views/widgets/app_logo.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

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
              const AppLogo(radius: 56),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Quizrena',
                style: textTheme.headlineLarge?.copyWith(
                  color: colors.onPrimary,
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
