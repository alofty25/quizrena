import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/features/game_setup/models/trivia_category.dart';

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    super.key,
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<TriviaCategory> categories;
  final TriviaCategory selected;
  final ValueChanged<TriviaCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    return Wrap(
      spacing: spacing.sm,
      runSpacing: spacing.sm,
      children: [
        for (final c in categories)
          ChoiceChip(
            avatar: Icon(c.icon),
            label: Text(c.name),
            selected: c.id == selected.id,
            onSelected: (_) => onSelected(c),
          ),
      ],
    );
  }
}