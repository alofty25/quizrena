import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/sample_data/leaderboard_sample_data.dart';

class ChallengesTab extends StatelessWidget {
  const ChallengesTab({
    super.key,
    required this.showSent,
    required this.onChanged,
  });

  final bool showSent; // true = Sent, false = Received
  final ValueChanged<bool> onChanged; // like onToggleTheme, but sends a value

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = showSent ? sentChallenges : receivedChallenges;

    return Column(
      children: [
        Padding(
          padding: AppSpacing.pagePadding,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(
                value: true,
                label: Text('Sent'),
                icon: Icon(Icons.north_east),
              ),
              ButtonSegment<bool>(
                value: false,
                label: Text('Received'),
                icon: Icon(Icons.south_west),
              ),
            ],
            selected: {showSent},
            onSelectionChanged: (selection) => onChanged(selection.first),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Card(
                  child: ListTile(
                    leading: const Icon(Icons.sports_kabaddi),
                    title: Text('vs ${item['name']}'),
                    subtitle: Text(item['category']!),
                    trailing: Text(
                      item['status']!,
                      style: textTheme.labelLarge,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
