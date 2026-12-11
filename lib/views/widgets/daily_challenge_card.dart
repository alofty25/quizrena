import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';

class DailyChallengeCard extends StatelessWidget {
  const DailyChallengeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: colors.primaryContainer,
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            Icon(
              Icons.emoji_events,
              size: 40,
              color: colors.onPrimaryContainer,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daily Challenge',
                    style: textTheme.titleLarge?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    'Not played yet today',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () {
                RouteGuards.navigateGuarded(
                  context,
                  AppRoutes.dailyChallenge,
                  featureName: 'Daily Challenge',
                );
              },
              child: const Text('Play'),
            ),
          ],
        ),
      ),
    );
  }
}
