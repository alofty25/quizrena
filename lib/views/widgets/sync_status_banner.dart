import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/viewmodels/sync_view_model.dart';

/// "3 scores waiting to upload". Tap to try again now.
/// Takes no space when every score is uploaded.
class SyncStatusBanner extends StatelessWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    // Null in tests and previews without sync
    final SyncViewModel? sync = context.watch<SyncViewModel?>();
    final bool visible = sync != null && sync.waitingCount > 0;

    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _buildCard(context, sync),
            )
          : const SizedBox(width: double.infinity),
    );
  }

  Widget _buildCard(BuildContext context, SyncViewModel sync) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final int count = sync.waitingCount;
    final String scores = count == 1 ? '1 score' : '$count scores';

    return Card(
      margin: EdgeInsets.zero,
      color: colors.secondaryContainer,
      child: ListTile(
        iconColor: colors.onSecondaryContainer,
        textColor: colors.onSecondaryContainer,
        leading: sync.isUploading
            ? SizedBox.square(
                dimension: AppSpacing.lg,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.onSecondaryContainer,
                ),
              )
            : const Icon(Icons.cloud_upload_outlined),
        title: Text(
          sync.isUploading
              ? 'Uploading $scores...'
              : '$scores waiting to upload',
        ),
        subtitle: sync.isUploading ? null : const Text('Tap to try again'),
        onTap: sync.isUploading ? null : sync.retryNow,
      ),
    );
  }
}
