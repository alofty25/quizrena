import 'package:flutter/material.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';

class VoiceCommandsHelpSheet extends StatelessWidget {
  const VoiceCommandsHelpSheet({super.key, required this.screen});

  final VoiceScreenContext screen;

  static Future<void> show(
    BuildContext context, {
    required VoiceScreenContext screen,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => VoiceCommandsHelpSheet(screen: screen),
    );
  }

  String _screenLabel(VoiceScreenContext screen) {
    return switch (screen) {
      VoiceScreenContext.home => 'Home',
      VoiceScreenContext.gameSetup => 'Game Setup',
      VoiceScreenContext.question => 'Question',
      VoiceScreenContext.results => 'Results',
      VoiceScreenContext.leaderboardProfile => 'Leaderboards & Profile',
      VoiceScreenContext.questionPacks => 'Question Packs',
      VoiceScreenContext.settings => 'Settings',
    };
  }

  @override
  Widget build(BuildContext context) {
    final List<VoiceCommandSpec> commands = VoiceCommandParser.commandsFor(
      screen,
    );
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.record_voice_over_rounded, color: scheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Voice commands — ${_screenLabel(screen)}',
                    style: textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Tap the mic button and speak any phrase below.',
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: commands.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (BuildContext context, int index) {
                  final VoiceCommandSpec item = commands[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.mic_none_rounded,
                      color: scheme.primary,
                    ),
                    title: Text(
                      '"${item.phrase}"',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(item.description),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
