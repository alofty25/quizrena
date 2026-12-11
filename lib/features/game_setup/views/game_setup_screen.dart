import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/repositories/difficulty_repository.dart';
import 'package:quizrena/data/repositories/trivia_repository.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/view_models/game_setup_view_model.dart';
import 'package:quizrena/features/game_setup/views/widgets/category_picker.dart';
import 'package:quizrena/features/game_setup/views/widgets/difficulty_selector.dart';
import 'package:quizrena/features/game_setup/views/widgets/player_names_section.dart';
import 'package:quizrena/features/game_setup/views/widgets/question_count_selector.dart';
import 'package:quizrena/features/game_setup/views/widgets/setup_section.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';

class GameSetupScreen extends StatelessWidget {
  const GameSetupScreen({super.key, this.mode = GameMode.solo});

  final GameMode mode;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) =>
          GameSetupViewModel(
              mode: mode,
              repository: context.read<TriviaRepository?>(),
              difficultyRepository: context.read<DifficultyRepository?>(),
            )
            ..loadCategories()
            ..loadAdaptive(),
      child: const _GameSetupView(),
    );
  }
}

class _GameSetupView extends StatefulWidget {
  const _GameSetupView();

  @override
  State<_GameSetupView> createState() => _GameSetupViewState();
}

class _GameSetupViewState extends State<_GameSetupView> {
  final GlobalKey _playersKey = GlobalKey();

  Future<void> _onStart(GameSetupViewModel vm) async {
    final config = vm.start();
    if (config == null) return;
    if (vm.repository == null) {
      _openQuestions(const QuestionScreen());
      return;
    }

    final questions = await vm.loadQuestions(config);
    if (!mounted) return;
    if (questions == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(vm.error ?? 'Try again')));
      return;
    }
    final first = questions.first;
    _openQuestions(
      QuestionScreen(
        questionText: first.question,
        options: first.options,
        correctIndex: first.correctOptionIndex,
      ),
    );
  }

  void _openQuestions(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  List<Widget> _spaced(List<Widget> items, double gap) {
    return [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        items[i],
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<GameSetupViewModel>();
    final textTheme = Theme.of(context).textTheme;

    final categorySection = SetupSection(
      title: 'Category',
      trailing: vm.isOffline
          ? Chip(
              avatar: const Icon(Icons.cloud_off),
              label: const Text('Offline'),
              visualDensity: VisualDensity.compact,
            )
          : null,
      child: CategoryPicker(
        categories: vm.categories,
        selected: vm.category,
        onSelected: vm.selectCategory,
      ),
    );

    final difficultySection = SetupSection(
      title: 'Difficulty',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vm.canAdapt)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.auto_graph),
              title: const Text('Adaptive'),
              subtitle: Text(
                vm.adaptiveReason ?? 'Pick from your recent rounds',
              ),
              value: vm.isAdaptive,
              onChanged: vm.setAdaptive,
            ),
          DifficultySelector(
            selected: vm.difficulty,
            onChanged: vm.selectDifficulty,
            enabled: !vm.isAdaptive,
          ),
        ],
      ),
    );

    final countSection = SetupSection(
      title: 'Number of questions',
      trailing: Text('${vm.questionCount}', style: textTheme.titleLarge),
      child: QuestionCountSelector(
        count: vm.questionCount,
        onChanged: vm.setQuestionCount,
      ),
    );

    final playersSection = vm.isPassAndPlay
        ? SetupSection(
            title: 'Players',
            child: PlayerNamesSection(key: _playersKey),
          )
        : null;

    final startButton = FilledButton.icon(
      onPressed: vm.isLoading ? null : () => _onStart(vm),
      icon: vm.isLoading
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.play_arrow_rounded),
      label: const Text('Start'),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Game Setup')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= Breakpoints.tablet;

            if (!wide) {
              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _spaced([
                          categorySection,
                          difficultySection,
                          countSection,
                          ?playersSection,
                        ], AppSpacing.lg),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: startButton,
                  ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: categorySection,
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  flex: 2,
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _spaced([
                              difficultySection,
                              countSection,
                              ?playersSection,
                            ], AppSpacing.lg),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: startButton,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
