import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class ResultsActions extends StatelessWidget {
  const ResultsActions({
    super.key,
    required this.onPlayAgain,
    required this.onHome,
    required this.onSendChallenge,
  });

  final VoidCallback? onPlayAgain;
  final VoidCallback? onHome;
  final VoidCallback? onSendChallenge;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => FractionalTranslation(
        translation: Offset(0, value),
        child: Opacity(opacity: 1 - value, child: child),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onHome,
                  icon: const Icon(Icons.home),
                  label: const Text('Home'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onPlayAgain,
                  icon: const Icon(Icons.replay),
                  label: const Text('Play again'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton.icon(
            onPressed: onSendChallenge,
            icon: const Icon(Icons.send),
            label: const Text('Send as challenge'),
          ),
        ],
      ),
    );
  }
}
