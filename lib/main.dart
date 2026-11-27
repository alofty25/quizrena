import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_spacing.dart';
import 'core/theme/app_theme.dart';
import 'viewmodels/theme_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load the persisted theme before the first frame so the app starts in
  // the saved mode — avoids a light/dark flash on startup.
  final ThemeViewModel themeViewModel = ThemeViewModel();
  await themeViewModel.loadTheme();

  runApp(QuizrenaApp(themeViewModel: themeViewModel));
}

/// Root widget: exposes [ThemeViewModel] to the tree and applies the
/// selected [ThemeMode] to the [MaterialApp].
class QuizrenaApp extends StatelessWidget {
  const QuizrenaApp({super.key, required this.themeViewModel});

  final ThemeViewModel themeViewModel;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ThemeViewModel>.value(
      value: themeViewModel,
      child: Consumer<ThemeViewModel>(
        builder: (BuildContext context, ThemeViewModel viewModel, _) {
          return MaterialApp(
            title: 'Quizrena',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: viewModel.themeMode,
            home: const _ThemePreviewScreen(),
          );
        },
      ),
    );
  }
}

// TODO: Replace with Splash/Router once navigation is implemented.
class _ThemePreviewScreen extends StatelessWidget {
  const _ThemePreviewScreen();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    final QuizSemanticColors semantic =
        theme.extension<QuizSemanticColors>()!;
    final ThemeViewModel viewModel = context.watch<ThemeViewModel>();

    return Scaffold(
      appBar: AppBar(title: const Text('Quizrena · Theme preview')),
      body: SingleChildScrollView(
        padding: AppSpacing.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Theme mode', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SegmentedButton<ThemeMode>(
              segments: const <ButtonSegment<ThemeMode>>[
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined),
                  label: Text('System'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
              ],
              selected: <ThemeMode>{viewModel.themeMode},
              onSelectionChanged: (Set<ThemeMode> selection) {
                context.read<ThemeViewModel>().setThemeMode(selection.first);
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Typography', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text('Headline medium', style: textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.xs),
            Text('Title medium — section header', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Body medium — default reading text for questions and answers.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('LABEL LARGE — buttons and badges', style: textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xl),
            Text('Buttons', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                ElevatedButton(
                  onPressed: () {},
                  child: const Text('Elevated'),
                ),
                FilledButton(
                  onPressed: () {},
                  child: const Text('Filled'),
                ),
                OutlinedButton(
                  onPressed: () {},
                  child: const Text('Outlined'),
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text('Text'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Inputs', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            const TextField(
              decoration: InputDecoration(
                labelText: 'Nickname',
                hintText: 'Who is playing?',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const TextField(
              decoration: InputDecoration(
                labelText: 'Nickname',
                errorText: 'Nickname is already taken',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Card', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Card(
              child: Padding(
                padding: AppSpacing.cardPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('General Knowledge', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '12 questions · Medium difficulty',
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Trivia states', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                _SemanticBadge(
                  label: 'Correct',
                  icon: Icons.check_circle_outline,
                  background: semantic.correctAnswer,
                  foreground: semantic.onCorrectAnswer,
                ),
                _SemanticBadge(
                  label: 'Wrong',
                  icon: Icons.cancel_outlined,
                  background: semantic.wrongAnswer,
                  foreground: semantic.onWrongAnswer,
                ),
                _SemanticBadge(
                  label: '5 streak',
                  icon: Icons.local_fire_department_outlined,
                  background: semantic.streakHighlight,
                  // Documented pairing: AA contrast in light and dark.
                  foreground: theme.colorScheme.onSecondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: <Widget>[
                Icon(
                  Icons.timer_outlined,
                  size: AppSpacing.lg,
                  color: semantic.timerWarning,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    '00:05 — running out of time!',
                    style: textTheme.bodyMedium
                        ?.copyWith(color: semantic.timerWarning),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxl),
          ],
        ),
      ),
    );
  }
}

/// Pill badge used to demo [QuizSemanticColors].
class _SemanticBadge extends StatelessWidget {
  const _SemanticBadge({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Container(
      padding: AppSpacing.badgePadding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: AppSpacing.md, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: textTheme.labelLarge?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}
