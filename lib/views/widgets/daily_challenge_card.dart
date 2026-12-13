import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';

class DailyChallengeCard extends StatelessWidget {
  const DailyChallengeCard({super.key, this.todayScore});

  /// Score of today's daily challenge, or null if it was not played yet.
  final int? todayScore;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bool played = todayScore != null;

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
                    played
                        ? 'Played today: $todayScore points'
                        : 'Not played yet today',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: played
                  ? null
                  : () {
                      RouteGuards.navigateGuarded(
                        context,
                        AppRoutes.dailyChallenge,
                        featureName: 'Daily Challenge',
                      );
                    },
              child: Text(played ? 'Done' : 'Play'),
            ),
          ],
        ),
      ),
    );
  }
}
