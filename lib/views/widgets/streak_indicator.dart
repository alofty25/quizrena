import 'package:flutter/material.dart';

class StreakIndicator extends StatelessWidget {
  const StreakIndicator({super.key, required this.days});

  final int days; // placeholder value for now

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: ListTile(
        leading: Icon(
          Icons.local_fire_department,
          color: colors.secondary,
          size: 36,
        ),
        title: Text('$days-day streak', style: textTheme.titleMedium),
        subtitle: const Text('Play today to keep it going'),
      ),
    );
  }
}
