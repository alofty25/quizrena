import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/core/theme/qiri_chat_colors.dart';
import 'package:quizrena/viewmodels/chat_view_model.dart';

/// Card in the middle of the chat while the model can't be reached.
class SleepingPanel extends StatelessWidget {
  const SleepingPanel({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final QiriChatColors qiri = Theme.of(context).extension<QiriChatColors>()!;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Container(
      margin: AppSpacing.pagePadding,
      padding: AppSpacing.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: qiri.panel,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: qiri.chipBorder),
        boxShadow: [
          BoxShadow(
            color: qiri.glow.withValues(alpha: 0.35),
            blurRadius: AppSpacing.lg,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bedtime, color: qiri.onChip),
          const SizedBox(height: AppSpacing.sm),
          Text(
            ChatViewModel.sleepingText,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: qiri.onChip),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Try again in a little while.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: qiri.onBackgroundMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: qiri.userBubble,
              foregroundColor: qiri.onUserBubble,
            ),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
