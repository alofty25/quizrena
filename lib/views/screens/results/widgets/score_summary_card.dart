import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class ScoreSummaryCard extends StatelessWidget {
  const ScoreSummaryCard({
    super.key,
    required this.score,
    required this.correctCount,
    required this.totalQuestions,
    required this.totalTimeSeconds,
    required this.bestStreak,
  });

  final int score;
  final int correctCount;
  final int totalQuestions;
  final int totalTimeSeconds;
  final int bestStreak;

  static const Duration _countUpDuration = Duration(milliseconds: 1200);

  double get _accuracy =>
      totalQuestions == 0 ? 0 : correctCount / totalQuestions;

  String get _formattedTime {
    final minutes = totalTimeSeconds ~/ 60;
    final seconds = totalTimeSeconds % 60;
    return minutes == 0 ? '${seconds}s' : '${minutes}m ${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          children: [
            Text(
              'Final score',
              style: textTheme.labelLarge?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            TweenAnimationBuilder<int>(
              tween: IntTween(begin: 0, end: score),
              duration: _countUpDuration,
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => Text(
                '$value',
                style: textTheme.displayMedium?.copyWith(color: colors.primary),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: _accuracy),
              duration: _countUpDuration,
              curve: Curves.easeOutCubic,
              builder: (context, value, _) => ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                child: LinearProgressIndicator(value: value, minHeight: 8),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '$correctCount of $totalQuestions correct',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                _Stat(
                  icon: Icons.track_changes,
                  value: '${(_accuracy * 100).round()}%',
                  label: 'Accuracy',
                ),
                _Stat(icon: Icons.timer, value: _formattedTime, label: 'Time'),
                _Stat(
                  icon: Icons.local_fire_department,
                  value: '$bestStreak',
                  label: 'Best streak',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: colors.secondary),
          const SizedBox(height: AppSpacing.xs),
          Text(value, style: textTheme.titleMedium),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
