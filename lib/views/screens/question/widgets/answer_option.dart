import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// One tappable answer: a letter badge (A, B, C, D) and the answer text.
///
/// The tile grows with its text, so long answers wrap instead of overflowing.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.label,
    required this.text,
    required this.onTap,
  });

  /// Letter shown in the badge, e.g. `A`.
  final String label;

  /// Answer text.
  final String text;

  final VoidCallback? onTap;

  /// Smallest tile height; keeps a comfortable touch target.
  static const double minHeight = 56;

  /// Diameter of the letter badge.
  static const double badgeSize = 32;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(AppSpacing.radiusMd),
    );

    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant, width: 2),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Row(
              children: <Widget>[
                Container(
                  width: badgeSize,
                  height: badgeSize,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    label,
                    style: textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    text,
                    style: textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
