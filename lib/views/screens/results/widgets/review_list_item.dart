import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_colors.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';

class ReviewListItem extends StatelessWidget {
  const ReviewListItem({
    super.key,
    required this.record,
    this.showPoints = true,
  });

  final MatchAnswerRecord record;

  /// Past matches do not store points per question, so the review hides them.
  final bool showPoints;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final question = record.question;

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NumberBadge(number: record.questionNumber),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    question.displayQuestion,
                    style: textTheme.bodyLarge,
                    textDirection: question.isShownInArabic
                        ? TextDirection.rtl
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _PlayerAnswer(record: record),
                  if (!record.isCorrect) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _AnswerLine(
                      mark: const _Mark(correct: true),
                      text:
                          'Correct: ${question.inlineOption(question.correctAnswer)}',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 14,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '${record.timeTakenSeconds}s',
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (showPoints) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '+${record.pointsEarned}',
                    style: textTheme.labelMedium?.copyWith(
                      color: record.pointsEarned > 0
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (record.usedFiftyFifty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                    child: Text(
                      '50/50',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerAnswer extends StatelessWidget {
  const _PlayerAnswer({required this.record});

  final MatchAnswerRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    if (record.wasSkipped) {
      return _AnswerLine(
        mark: Icon(Icons.skip_next, size: 20, color: colors.onSurfaceVariant),
        text: 'Skipped',
      );
    }
    if (record.wasTimedOut) {
      return _AnswerLine(
        mark: Icon(Icons.timer_off, size: 20, color: colors.onSurfaceVariant),
        text: "Time's up",
      );
    }
    final answer = record.question.inlineOption(record.chosenAnswer!);
    return _AnswerLine(
      mark: _Mark(correct: record.isCorrect),
      text: 'Your answer: $answer',
    );
  }
}

class _AnswerLine extends StatelessWidget {
  const _AnswerLine({required this.mark, required this.text});

  final Widget mark;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        mark,
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.correct});

  final bool correct;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<QuizSemanticColors>()!;

    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: correct ? semantic.correctAnswer : semantic.wrongAnswer,
        shape: BoxShape.circle,
      ),
      child: Icon(
        correct ? Icons.check : Icons.close,
        size: 14,
        color: correct ? semantic.onCorrectAnswer : semantic.onWrongAnswer,
      ),
    );
  }
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return CircleAvatar(
      radius: 16,
      backgroundColor: colors.primaryContainer,
      child: Text(
        '$number',
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: colors.onPrimaryContainer),
      ),
    );
  }
}
