import 'package:flutter/material.dart';
import 'package:quizrena/features/game_setup/view_models/game_setup_view_model.dart';

class QuestionCountSelector extends StatelessWidget {
  const QuestionCountSelector({
    super.key,
    required this.count,
    required this.onChanged,
  });

  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const min = GameSetupViewModel.minQuestions;
    const max = GameSetupViewModel.maxQuestions;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Slider(
          value: count.toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          label: '$count',
          onChanged: (v) => onChanged(v.round()),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('$min', style: textTheme.bodySmall),
            Text('$max', style: textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}
