import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Top block of the question screen: close button, current player
/// (pass-and-play), countdown timer, question counter and score.
///
/// The timer turns to the theme's warning color when [lowTimeThreshold]
/// seconds or fewer remain.
class QuestionHeader extends StatelessWidget {
  const QuestionHeader({
    super.key,
    required this.playerName,
    required this.questionNumber,
    required this.totalQuestions,
    required this.score,
    required this.remainingSeconds,
    required this.totalSeconds,
    this.progress,
    this.isPaused = false,
    this.onClose,
  });

  /// Seconds left at which the timer switches to its warning color.
  static const int lowTimeThreshold = 5;

  final String playerName;
  final int questionNumber;
  final int totalQuestions;
  final int score;
  final int remainingSeconds;
  final int totalSeconds;

  /// Optional normalized countdown progress in `[0.0, 1.0]` for smooth bar
  /// updates; falls back to `remainingSeconds / totalSeconds` when omitted.
  final double? progress;

  /// Whether the active countdown is paused (e.g., while app is inactive).
  final bool isPaused;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final QuizSemanticColors semantic = Theme.of(context)
        .extension<QuizSemanticColors>()!;

    final bool isLow = remainingSeconds <= lowTimeThreshold;
    final double barProgress = progress != null
        ? progress!.clamp(0.0, 1.0).toDouble()
        : totalSeconds > 0
        ? (remainingSeconds / totalSeconds).clamp(0.0, 1.0).toDouble()
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded),
              tooltip: 'Quit game',
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                "$playerName's turn",
                style: textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            _TimerPill(
              remainingSeconds: remainingSeconds,
              isLow: isLow,
              isPaused: isPaused,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Question $questionNumber of $totalQuestions',
                style: textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(Icons.star_rounded, color: scheme.secondary),
            const SizedBox(width: AppSpacing.xs),
            Text('$score pts', style: textTheme.titleMedium),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        LinearProgressIndicator(
          value: barProgress,
          minHeight: AppSpacing.sm,
          borderRadius: const BorderRadius.all(
            Radius.circular(AppSpacing.radiusFull),
          ),
          color: isLow ? semantic.timerWarning : null,
        ),
      ],
    );
  }
}

class _TimerPill extends StatelessWidget {
  const _TimerPill({
    required this.remainingSeconds,
    required this.isLow,
    required this.isPaused,
  });

  final int remainingSeconds;
  final bool isLow;
  final bool isPaused;

  String get _formatted {
    final int minutes = remainingSeconds ~/ 60;
    final int seconds = remainingSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final QuizSemanticColors semantic = Theme.of(context)
        .extension<QuizSemanticColors>()!;
    final Color color = isLow ? semantic.timerWarning : scheme.onSurface;

    return Semantics(
      label: isPaused
          ? 'Paused, $remainingSeconds seconds left'
          : '$remainingSeconds seconds left',
      excludeSemantics: true,
      child: Container(
        padding: AppSpacing.badgePadding,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: const BorderRadius.all(
            Radius.circular(AppSpacing.radiusFull),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isPaused ? Icons.pause_rounded : Icons.timer_outlined,
              color: color,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              _formatted,
              style: textTheme.titleMedium?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
