import 'package:flutter/material.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/views/widgets/app_logo.dart';

// One layout shared by Login, Register and Forgot password
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.form,
    this.showBack = false,
  });

  final String title;
  final Widget form;
  final bool showBack; // true = AppBar with the back arrow

  @override
  Widget build(BuildContext context) {
    // MediaQuery tells us the screen size right now
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      appBar: showBack ? AppBar() : null,
      body: SafeArea(
        child: width >= Breakpoints.tablet
            ? _buildWideLayout(context)
            : _buildPhoneLayout(context),
      ),
    );
  }

  // Phone: logo, title and form in one scrolling column
  Widget _buildPhoneLayout(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            const AppLogo(radius: 36),
            const SizedBox(height: AppSpacing.md),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.lg),
            form,
          ],
        ),
      ),
    );
  }

  // Tablet / landscape: branding panel on the left, form on the right
  Widget _buildWideLayout(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Expanded(
          child: Container(
            color: colors.primary,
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
                  Text(
                    'Test your knowledge',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: ConstrainedBox(
                // keeps the form from stretching across a wide tablet
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  children: [
                    Text(title, style: textTheme.headlineSmall),
                    const SizedBox(height: AppSpacing.lg),
                    form,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
