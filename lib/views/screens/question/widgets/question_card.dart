import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Card holding the question text. Long questions wrap onto as many lines
/// as they need; the screen scrolls instead of clipping.
class QuestionCard extends StatelessWidget {
  const QuestionCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: AppSpacing.all(AppSpacing.lg),
        child: Text(text, style: textTheme.titleLarge),
      ),
    );
  }
}
