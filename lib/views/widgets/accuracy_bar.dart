import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class AccuracyBar extends StatelessWidget {
  const AccuracyBar({super.key, required this.label, required this.percent});

  final String label;
  final int percent; // 0 to 100

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: textTheme.bodyMedium),
            Text('$percent%', style: textTheme.labelLarge),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: AppSpacing.sm,
          ),
        ),
      ],
    );
  }
}
