import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class SetupSection extends StatelessWidget {
  const SetupSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: textTheme.titleMedium)),
            ?trailing,
          ],
        ),
        SizedBox(height: context.spacing.sm),
        child,
      ],
    );
  }
}