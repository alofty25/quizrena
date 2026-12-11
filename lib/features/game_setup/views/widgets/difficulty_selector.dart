import 'package:flutter/material.dart';
import 'package:quizrena/features/game_setup/models/difficulty.dart';

class DifficultySelector extends StatelessWidget {
  const DifficultySelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });

  final Difficulty selected;
  final ValueChanged<Difficulty> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<Difficulty>(
      showSelectedIcon: false,
      segments: [
        for (final d in Difficulty.values)
          ButtonSegment<Difficulty>(value: d, label: Text(d.label)),
      ],
      selected: {selected},
      onSelectionChanged: enabled ? (s) => onChanged(s.first) : null,
    );
  }
}
