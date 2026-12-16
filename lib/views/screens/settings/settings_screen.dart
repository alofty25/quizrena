import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/routes/app_router.dart';
import 'package:quizrena/viewmodels/question_language_viewmodel.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/settings/widgets/question_language_card.dart';
import 'package:quizrena/views/widgets/voice_command_button.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';

/// App settings screen: voice auto-read toggle, questions language and
/// appearance mode.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const double _maxContentWidth = 640;

  void _handleVoiceCommand(BuildContext context, VoiceCommandAction action) {
    switch (action) {
      case VoiceCommandAction.home:
        AppRouter.goHome(context);
      case VoiceCommandAction.help:
        VoiceCommandsHelpSheet.show(
          context,
          screen: VoiceScreenContext.settings,
        );
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final SettingsViewModel settings = context.watch<SettingsViewModel>();
    final ThemeViewModel? themeViewModel = _watchOptional<ThemeViewModel>(
      context,
    );
    final bool hasQuestionLanguage =
        _watchOptional<QuestionLanguageViewModel>(context) != null;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          IconButton(
            onPressed: () => VoiceCommandsHelpSheet.show(
              context,
              screen: VoiceScreenContext.settings,
            ),
            icon: const Icon(Icons.help_outline),
            tooltip: 'Voice commands',
          ),
          VoiceCommandButton(
            screen: VoiceScreenContext.settings,
            compact: true,
            onCommand: (action) => _handleVoiceCommand(context, action),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWide = constraints.maxWidth >= Breakpoints.tablet;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: ListView(
                  padding: isWide
                      ? AppSpacing.all(AppSpacing.lg)
                      : AppSpacing.pagePadding,
                  children: <Widget>[
                    Text(
                      'Voice',
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      child: SwitchListTile(
                        secondary: const Icon(Icons.record_voice_over_rounded),
                        title: const Text('Auto-read questions'),
                        subtitle: const Text(
                          'Read each question and options A–D aloud automatically',
                        ),
                        value: settings.autoReadQuestions,
                        onChanged: settings.setAutoReadQuestions,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Notifications',
                      style: textTheme.titleSmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      child: SwitchListTile(
                        secondary: const Icon(Icons.notifications_rounded),
                        title: const Text('Notifications'),
                        subtitle: const Text(
                          'Daily challenge, streak and challenge alerts',
                        ),
                        value: settings.notificationsEnabled,
                        onChanged: settings.setNotificationsEnabled,
                      ),
                    ),
                    if (hasQuestionLanguage) ...<Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Questions',
                        style: textTheme.titleSmall?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const QuestionLanguageCard(),
                    ],
                    if (themeViewModel != null) ...<Widget>[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Appearance',
                        style: textTheme.titleSmall?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Card(
                        child: Padding(
                          padding: AppSpacing.cardPadding,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('Theme', style: textTheme.titleMedium),
                              const SizedBox(height: AppSpacing.sm),
                              SizedBox(
                                width: double.infinity,
                                child: SegmentedButton<ThemeMode>(
                                  segments: const <ButtonSegment<ThemeMode>>[
                                    ButtonSegment<ThemeMode>(
                                      value: ThemeMode.system,
                                      label: Text('System'),
                                      icon: Icon(Icons.brightness_auto_rounded),
                                    ),
                                    ButtonSegment<ThemeMode>(
                                      value: ThemeMode.light,
                                      label: Text('Light'),
                                      icon: Icon(Icons.light_mode_rounded),
                                    ),
                                    ButtonSegment<ThemeMode>(
                                      value: ThemeMode.dark,
                                      label: Text('Dark'),
                                      icon: Icon(Icons.dark_mode_rounded),
                                    ),
                                  ],
                                  selected: <ThemeMode>{
                                    themeViewModel.themeMode,
                                  },
                                  onSelectionChanged:
                                      (Set<ThemeMode> selection) {
                                        if (selection.isNotEmpty) {
                                          themeViewModel.setThemeMode(
                                            selection.first,
                                          );
                                        }
                                      },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static T? _watchOptional<T>(BuildContext context) {
    try {
      return context.watch<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}
