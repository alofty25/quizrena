import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

/// Lays out answer tiles in one column, or in a two-column grid (2x2 for
/// four answers).
///
/// In the grid, tiles that share a row are stretched to the same height so
/// a long answer next to a short one still looks tidy. A last odd tile
/// keeps its half width.
class AnswerOptionsLayout extends StatelessWidget {
  const AnswerOptionsLayout({
    super.key,
    required this.children,
    required this.twoColumns,
  });

  final List<Widget> children;
  final bool twoColumns;

  @override
  Widget build(BuildContext context) {
    if (!twoColumns) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            children[i],
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < children.length; i += 2) ...<Widget>[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: children[i]),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
