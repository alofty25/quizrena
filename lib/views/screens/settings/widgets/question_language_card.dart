import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/viewmodels/question_language_viewmodel.dart';

class QuestionLanguageCard extends StatelessWidget {
  const QuestionLanguageCard({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<QuestionLanguageViewModel>();
    final textTheme = Theme.of(context).textTheme;
    final downloading =
        viewModel.isDownloading &&
        viewModel.selected == QuestionLanguage.arabic;

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Questions language', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<QuestionLanguage>(
                segments: const [
                  ButtonSegment(
                    value: QuestionLanguage.english,
                    label: Text('En'),
                    tooltip: 'English',
                  ),
                  ButtonSegment(
                    value: QuestionLanguage.arabic,
                    label: Text('ع'),
                    tooltip: 'Arabic',
                  ),
                ],
                selected: {viewModel.selected},
                onSelectionChanged: (selection) =>
                    viewModel.select(selection.first),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: downloading
                  ? const _Downloading()
                  : viewModel.hasFailed
                  ? _DownloadFailed(
                      onRetry: () => viewModel.select(QuestionLanguage.arabic),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Downloading extends StatelessWidget {
  const _Downloading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(child: Text('Downloading Arabic (about 30 MB)')),
        ],
      ),
    );
  }
}

class _DownloadFailed extends StatelessWidget {
  const _DownloadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: colors.error),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Text("Couldn't download Arabic. Check your connection."),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
