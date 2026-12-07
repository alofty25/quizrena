import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/game_mode.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';

class GameModeCard extends StatelessWidget {
  const GameModeCard({super.key, required this.mode});

  final GameMode mode;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const QuestionScreen()),
        ), // temporary: goes to Game Setup once navigation is wired
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(mode.icon, size: 40, color: colors.primary),
              const SizedBox(height: AppSpacing.sm),
              Text(
                mode.title,
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              Text(
                mode.subtitle,
                style: textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
