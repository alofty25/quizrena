import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Bottom action row: the 50/50 and skip lifelines plus the microphone
/// button for voice answers and commands.
///
/// A `null` callback disables its button, which is how a used lifeline is
/// shown.
class LifelineBar extends StatelessWidget {
  const LifelineBar({
    super.key,
    required this.onFiftyFifty,
    required this.onSkip,
    required this.onMic,
    this.onMicLongPress,
    this.isListening = false,
  });

  final VoidCallback? onFiftyFifty;
  final VoidCallback? onSkip;
  final VoidCallback? onMic;
  final VoidCallback? onMicLongPress;
  final bool isListening;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ButtonStyle compact = OutlinedButton.styleFrom(
      padding: AppSpacing.horizontal(AppSpacing.md),
    );
    final ButtonStyle micStyle = isListening
        ? IconButton.styleFrom(
            minimumSize: const Size(48, 48),
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          )
        : IconButton.styleFrom(minimumSize: const Size(48, 48));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Divider(height: 1),
        Padding(
          padding: AppSpacing.pagePadding,
          child: Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onFiftyFifty,
                  style: compact,
                  icon: const Icon(Icons.contrast_rounded),
                  label: const Text('50/50'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onSkip,
                  style: compact,
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('Skip'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              GestureDetector(
                onLongPress: onMicLongPress,
                child: IconButton.filled(
                  onPressed: onMic,
                  icon: Icon(
                    isListening ? Icons.stop_rounded : Icons.mic_rounded,
                  ),
                  tooltip: isListening ? 'Stop listening' : 'Answer by voice',
                  style: micStyle,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
