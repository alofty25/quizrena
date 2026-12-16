import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Visual state of an [AnswerOption].
enum AnswerState {
  /// Not picked yet.
  idle,

  /// Picked by the player, not revealed yet.
  selected,

  /// Revealed as the right answer.
  correct,

  /// Revealed as the player's wrong pick.
  wrong,

  /// Removed by the 50/50 lifeline.
  eliminated,
}

/// One tappable answer: a letter badge (A, B, C, D), the answer text and,
/// once revealed, a check or cross icon.
///
/// The tile grows with its text, so long answers wrap instead of overflowing.
/// Every color comes from the theme; correct and wrong use
/// [QuizSemanticColors]. Icons back up the colors so the result never
/// depends on color alone.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.label,
    required this.text,
    required this.state,
    required this.onTap,
    this.textDirection,
  });

  /// Letter shown in the badge, e.g. `A`.
  final String label;

  /// Answer text.
  final String text;

  /// Direction of [text] only, the badge stays on the left.
  final TextDirection? textDirection;

  final AnswerState state;

  final VoidCallback? onTap;

  /// Smallest tile height; keeps a comfortable touch target.
  static const double minHeight = 56;

  /// Diameter of the letter badge.
  static const double badgeSize = 32;

  /// Opacity of an eliminated tile, matching the theme's disabled look.
  static const double _eliminatedAlpha = 0.38;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final QuizSemanticColors semantic = Theme.of(context)
        .extension<QuizSemanticColors>()!;
    final _OptionColors colors = _colorsFor(scheme, semantic);
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(AppSpacing.radiusMd),
    );
    final bool enabled = state != AnswerState.eliminated;

    return Semantics(
      selected: state == AnswerState.selected,
      child: Material(
        color: colors.background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border, width: 2),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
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
                      color: colors.badgeBackground,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      label,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.badgeForeground,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      text,
                      textDirection: textDirection,
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.foreground,
                        decoration: enabled ? null : TextDecoration.lineThrough,
                      ),
                    ),
                  ),
                  if (state == AnswerState.correct) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(
                      Icons.check_circle_rounded,
                      color: colors.foreground,
                      semanticLabel: 'Correct',
                    ),
                  ],
                  if (state == AnswerState.wrong) ...<Widget>[
                    const SizedBox(width: AppSpacing.sm),
                    Icon(
                      Icons.cancel_rounded,
                      color: colors.foreground,
                      semanticLabel: 'Wrong',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  _OptionColors _colorsFor(ColorScheme scheme, QuizSemanticColors semantic) {
    return switch (state) {
      AnswerState.idle => _OptionColors(
        background: scheme.surfaceContainerLow,
        border: scheme.outlineVariant,
        foreground: scheme.onSurface,
        badgeBackground: scheme.surfaceContainerHighest,
        badgeForeground: scheme.onSurface,
      ),
      AnswerState.selected => _OptionColors(
        background: scheme.primaryContainer,
        border: scheme.primary,
        foreground: scheme.onPrimaryContainer,
        badgeBackground: scheme.primary,
        badgeForeground: scheme.onPrimary,
      ),
      AnswerState.correct => _OptionColors(
        background: semantic.correctAnswer,
        border: semantic.correctAnswer,
        foreground: semantic.onCorrectAnswer,
        badgeBackground: semantic.onCorrectAnswer,
        badgeForeground: semantic.correctAnswer,
      ),
      AnswerState.wrong => _OptionColors(
        background: semantic.wrongAnswer,
        border: semantic.wrongAnswer,
        foreground: semantic.onWrongAnswer,
        badgeBackground: semantic.onWrongAnswer,
        badgeForeground: semantic.wrongAnswer,
      ),
      AnswerState.eliminated => _OptionColors(
        background: scheme.surface,
        border: scheme.outlineVariant,
        foreground: scheme.onSurface.withValues(alpha: _eliminatedAlpha),
        badgeBackground: scheme.surfaceContainerLow,
        badgeForeground: scheme.onSurface.withValues(alpha: _eliminatedAlpha),
      ),
    };
  }
}

class _OptionColors {
  const _OptionColors({
    required this.background,
    required this.border,
    required this.foreground,
    required this.badgeBackground,
    required this.badgeForeground,
  });

  final Color background;
  final Color border;
  final Color foreground;
  final Color badgeBackground;
  final Color badgeForeground;
}
