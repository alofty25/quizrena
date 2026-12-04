import 'package:flutter/material.dart';
import 'package:quizrena/features/game_setup/models/difficulty.dart';

class DifficultySelector extends StatelessWidget {
  const DifficultySelector({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Difficulty selected;
  final ValueChanged<Difficulty> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<Difficulty>(
      showSelectedIcon: false,
      segments: [
        for (final d in Difficulty.values)
          ButtonSegment<Difficulty>(value: d, label: Text(d.label)),
      ],
      selected: {selected},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}
