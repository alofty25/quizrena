import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Compact status bar shown above [LifelineBar] while listening for a spoken
/// answer or prompting the player to retry when an utterance isn't understood.
class VoiceStatusBanner extends StatelessWidget {
  const VoiceStatusBanner({
    super.key,
    required this.isListening,
    this.partialTranscript = '',
    this.feedbackMessage,
    this.onRetry,
    this.onStop,
    this.onDismiss,
  });

  final bool isListening;
  final String partialTranscript;
  final String? feedbackMessage;
  final VoidCallback? onRetry;
  final VoidCallback? onStop;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    if (!isListening && feedbackMessage == null) {
      return const SizedBox.shrink();
    }

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Color containerColor = isListening
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh;
    final Color foregroundColor = isListening
        ? scheme.onPrimaryContainer
        : scheme.onSurface;

    final String message = isListening
        ? (partialTranscript.trim().isNotEmpty
              ? 'Heard: "${partialTranscript.trim()}"'
              : 'Listening… say "A", "option B", or the answer')
        : feedbackMessage!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Material(
        color: containerColor,
        borderRadius: const BorderRadius.all(
          Radius.circular(AppSpacing.radiusMd),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                isListening
                    ? Icons.graphic_eq_rounded
                    : Icons.info_outline_rounded,
                color: foregroundColor,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: textTheme.bodyMedium?.copyWith(color: foregroundColor),
                ),
              ),
              if (isListening && onStop != null)
                TextButton(onPressed: onStop, child: const Text('Stop')),
              if (!isListening && onRetry != null)
                TextButton(onPressed: onRetry, child: const Text('Try again')),
              if (!isListening && onDismiss != null)
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Dismiss',
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
