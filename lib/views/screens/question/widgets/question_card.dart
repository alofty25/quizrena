import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Card holding the question text. Long questions wrap onto as many lines
/// as they need; the screen scrolls instead of clipping.
///
/// Translated questions carry the Google Translate attribution.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.text,
    this.textDirection,
    this.isTranslated = false,
  });

  final String text;
  final TextDirection? textDirection;
  final bool isTranslated;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Card(
      color: scheme.surfaceContainerHigh,
      child: Padding(
        padding: AppSpacing.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              text,
              style: textTheme.titleLarge,
              textDirection: textDirection,
            ),
            if (isTranslated) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.translate_rounded,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'powered by Google Translate',
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
