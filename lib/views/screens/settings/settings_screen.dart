import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';

/// App settings screen: voice auto-read toggle and appearance mode.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const double _maxContentWidth = 640;

  @override
  Widget build(BuildContext context) {
    final SettingsViewModel settings = context.watch<SettingsViewModel>();
    final ThemeViewModel? themeViewModel = _watchOptional<ThemeViewModel>(
      context,
    );
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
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

