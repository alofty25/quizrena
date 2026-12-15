import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/views/screens/question_packs/pack_draft.dart';

class QuestionForm extends StatelessWidget {
  const QuestionForm({super.key, required this.draft});

  final PackDraft draft;

  static const List<String> _letters = ['A', 'B', 'C', 'D'];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: draft.changes,
      builder: (context, _) {
        final editing = draft.editingIndex != null;

        return Card(
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      editing ? Icons.edit_note : Icons.add_circle_outline,
                      color: colors.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      editing
                          ? 'Edit question ${draft.editingIndex! + 1}'
                          : 'Add a question',
                      style: textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: draft.question,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Question',
                    fillColor: colors.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < 4; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Row(
                      children: [
                        _CorrectToggle(
                          letter: _letters[i],
                          selected: draft.correctIndex == i,
                          onTap: () => draft.markCorrect(i),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: TextField(
                            controller: draft.options[i],
                            decoration: InputDecoration(
                              labelText: 'Option ${_letters[i]}',
                              fillColor: colors.surfaceContainerHighest,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  'Tap a letter to mark the correct answer',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (draft.formStarted && draft.questionError != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    draft.questionError!,
                    style: textTheme.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSpacing.sm,
                  children: [
                    if (editing)
                      TextButton(
                        onPressed: draft.clearForm,
                        child: const Text('Cancel'),
                      ),
                    FilledButton.icon(
                      onPressed: draft.formComplete
                          ? draft.submitQuestion
                          : null,
                      icon: Icon(editing ? Icons.check : Icons.add),
                      label: Text(editing ? 'Update question' : 'Add question'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Letter badge that turns into a green check when it is the correct option
class _CorrectToggle extends StatelessWidget {
  const _CorrectToggle({
    required this.letter,
    required this.selected,
    required this.onTap,
  });

  final String letter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).extension<QuizSemanticColors>()!;

    return Tooltip(
      message: 'Mark $letter as correct',
      child: Semantics(
        button: true,
        selected: selected,
        child: InkResponse(
          onTap: onTap,
          radius: 28,
          child: AnimatedScale(
            scale: selected ? 1.15 : 1,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? semantic.correctAnswer
                    : colors.surfaceContainerHighest,
                border: Border.all(
                  color: selected ? semantic.correctAnswer : colors.outline,
                ),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: selected
                    ? Icon(
                        Icons.check,
                        key: const ValueKey('check'),
                        color: semantic.onCorrectAnswer,
                      )
                    : Text(
                        letter,
                        key: const ValueKey('letter'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
