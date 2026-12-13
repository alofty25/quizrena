import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/core/theme/qiri_chat_colors.dart';
import 'package:quizrena/viewmodels/chat_view_model.dart';

/// App bar title: Qiri's name with a status dot under it.
class QiriHeader extends StatelessWidget {
  const QiriHeader({
    super.key,
    required this.statusText,
    required this.isOnline,
  });

  final String statusText;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final QiriChatColors qiri = Theme.of(context).extension<QiriChatColors>()!;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          ChatViewModel.name,
          style: textTheme.titleLarge?.copyWith(color: qiri.onBackground),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.circle,
              size: AppSpacing.sm + AppSpacing.xs,
              color: isOnline ? qiri.online : qiri.offline,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              statusText,
              style: textTheme.bodySmall?.copyWith(
                color: qiri.onBackgroundMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
