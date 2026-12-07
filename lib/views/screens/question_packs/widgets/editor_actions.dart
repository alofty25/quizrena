import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class EditorActions extends StatelessWidget {
  const EditorActions({
    super.key,
    required this.shared,
    required this.onSave,
    required this.onPlay,
    required this.onShare,
    required this.onCopy,
  });

  final bool shared;
  final VoidCallback? onSave;
  final VoidCallback? onPlay;
  final VoidCallback? onShare;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final compact = OutlinedButton.styleFrom(
      padding: AppSpacing.horizontal(AppSpacing.md),
    );

    if (shared) {
      return Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Play'),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onCopy,
              style: compact,
              icon: const Icon(Icons.library_add),
              label: const Text('Save a copy'),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: onSave,
            style: FilledButton.styleFrom(
              padding: AppSpacing.horizontal(AppSpacing.md),
            ),
            icon: const Icon(Icons.save),
            label: const Text('Save'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPlay,
            style: compact,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Play'),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onShare,
            style: compact,
            icon: const Icon(Icons.share),
            label: const Text('Share'),
          ),
        ),
      ],
    );
  }
}
