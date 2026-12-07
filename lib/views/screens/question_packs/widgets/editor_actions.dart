import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class EditorActions extends StatelessWidget {
  const EditorActions({
    super.key,
    required this.shared,
    required this.onSave,
    required this.onPlay,
    required this.onShare,
    required this.onDelete,
    required this.onCopy,
  });

  final bool shared;
  final VoidCallback? onSave;
  final VoidCallback? onPlay;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    if (shared) {
      return Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          FilledButton.icon(
            onPressed: onPlay,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Play'),
          ),
          OutlinedButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.library_add),
            label: const Text('Save a copy'),
          ),
        ],
      );
    }

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: onSave,
          icon: const Icon(Icons.save),
          label: const Text('Save'),
        ),
        OutlinedButton.icon(
          onPressed: onPlay,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Play'),
        ),
        OutlinedButton.icon(
          onPressed: onShare,
          icon: const Icon(Icons.share),
          label: const Text('Share'),
        ),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline),
          color: colors.error,
          tooltip: 'Delete pack',
        ),
      ],
    );
  }
}
