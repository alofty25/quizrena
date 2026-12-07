import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_pack.dart';
import 'package:quizrena/views/screens/question_packs/pack_draft.dart';
import 'package:quizrena/views/screens/question_packs/widgets/editor_actions.dart';
import 'package:quizrena/views/screens/question_packs/widgets/pack_card.dart';
import 'package:quizrena/views/screens/question_packs/widgets/question_form.dart';
import 'package:quizrena/views/screens/question_packs/widgets/question_tile.dart';

class PackEditor extends StatelessWidget {
  const PackEditor({
    super.key,
    required this.draft,
    required this.onSave,
    required this.onPlay,
    required this.onShare,
    required this.onDelete,
    required this.onCopy,
  });

  final PackDraft draft;
  final VoidCallback onSave;
  final VoidCallback onPlay;
  final VoidCallback onShare;
  final VoidCallback onDelete;
  final VoidCallback onCopy;

  static const QuestionPack _newPack = QuestionPack(
    id: 'new',
    name: '',
    questions: [],
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final pack = draft.pack ?? _newPack;
        final shared = pack.isShared;

        return CustomScrollView(
          key: const PageStorageKey('pack-editor'),
          slivers: [
            SliverPadding(
              padding: AppSpacing.pagePadding,
              sliver: SliverList.list(
                children: [
                  _EditorHeader(
                    draft: draft,
                    pack: pack,
                    onDelete: draft.isNew ? null : onDelete,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  EditorActions(
                    shared: shared,
                    onSave: onSave,
                    onPlay: onPlay,
                    onShare: onShare,
                    onCopy: onCopy,
                  ),
                  if (!shared) ...[
                    const SizedBox(height: AppSpacing.lg),
                    QuestionForm(draft: draft),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  _QuestionsHeader(count: draft.questions.length),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.xxl,
              ),
              sliver: SliverList.builder(
                itemCount: draft.questions.length,
                itemBuilder: (context, index) =>
                    _buildQuestion(index, editable: !shared),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildQuestion(int index, {required bool editable}) {
    final question = draft.questions[index];
    final tile = QuestionTile(
      number: index + 1,
      question: question,
      editing: draft.editingIndex == index,
      onEdit: editable ? () => draft.editQuestion(index) : null,
    );

    return TweenAnimationBuilder<double>(
      key: ObjectKey(question),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      builder: (context, value, child) => Transform.scale(
        scale: 0.9 + 0.1 * value,
        child: Opacity(opacity: value.clamp(0, 1), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: editable
            ? _SwipeToDelete(
                question: question,
                onDelete: () => draft.removeQuestion(index),
                child: tile,
              )
            : tile,
      ),
    );
  }
}

class _EditorHeader extends StatelessWidget {
  const _EditorHeader({
    required this.draft,
    required this.pack,
    required this.onDelete,
  });

  final PackDraft draft;
  final QuestionPack pack;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut,
          builder: (context, value, child) =>
              Transform.scale(scale: value, child: child),
          child: PackCover(pack: pack, size: 72),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: pack.isShared
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pack.name, style: textTheme.headlineSmall),
                    Text(
                      'Shared by ${pack.author}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                )
              : TextField(
                  controller: draft.name,
                  style: textTheme.titleLarge,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Pack name'),
                ),
        ),
        if (!pack.isShared)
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

class _QuestionsHeader extends StatelessWidget {
  const _QuestionsHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Text('Questions', style: textTheme.titleLarge),
        const SizedBox(width: AppSpacing.sm),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Container(
            key: ValueKey(count),
            padding: AppSpacing.badgePadding,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            child: Text(
              '$count',
              style: textTheme.labelLarge?.copyWith(
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
        ),
        if (count == 0) ...[
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Add your first question above',
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SwipeToDelete extends StatelessWidget {
  const _SwipeToDelete({
    required this.question,
    required this.onDelete,
    required this.child,
  });

  final PackQuestion question;
  final VoidCallback onDelete;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Dismissible(
      key: ObjectKey(question),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: AppSpacing.horizontal(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        ),
        child: Icon(Icons.delete, color: colors.onErrorContainer),
      ),
      child: child,
    );
  }
}
