import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

// Used for both the global and the weekly ranking
class RankingList extends StatelessWidget {
  const RankingList({super.key, required this.entries, this.currentPlayerId});

  final List<Map<String, String>> entries;
  final String? currentPlayerId;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView.builder(
      padding: AppSpacing.pagePadding,
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final bool isCurrentPlayer = entry['uid'] == currentPlayerId;

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Card(
            color: isCurrentPlayer ? colors.primaryContainer : null,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: Text(entry['rank'] ?? '${index + 1}'),
              ),
              title: Text(
                entry['nickname']!,
                style: isCurrentPlayer
                    ? textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      )
                    : null,
              ),
              trailing: Text(
                '${entry['score']} pts',
                style: textTheme.titleMedium,
              ),
            ),
          ),
        );
      },
    );
  }
}
