import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Bottom action row: the 50/50 and skip lifelines plus the microphone
/// button for voice answers.
///
/// A `null` callback disables its button, which is how a used lifeline is
/// shown.
class LifelineBar extends StatelessWidget {
  const LifelineBar({
    super.key,
    required this.onFiftyFifty,
    required this.onSkip,
    required this.onMic,
  });

  final VoidCallback? onFiftyFifty;
  final VoidCallback? onSkip;
  final VoidCallback? onMic;

  @override
  Widget build(BuildContext context) {
    final ButtonStyle compact = OutlinedButton.styleFrom(
      padding: AppSpacing.horizontal(AppSpacing.md),
    );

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
              IconButton.filled(
                onPressed: onMic,
                icon: const Icon(Icons.mic_rounded),
                tooltip: 'Answer by voice',
                style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
