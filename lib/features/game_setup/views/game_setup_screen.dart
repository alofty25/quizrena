import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/view_models/game_setup_view_model.dart';
import 'package:quizrena/features/game_setup/views/widgets/category_picker.dart';
import 'package:quizrena/features/game_setup/views/widgets/difficulty_selector.dart';
import 'package:quizrena/features/game_setup/views/widgets/player_names_section.dart';
import 'package:quizrena/features/game_setup/views/widgets/question_count_selector.dart';
import 'package:quizrena/features/game_setup/views/widgets/setup_section.dart';

class GameSetupScreen extends StatelessWidget {
  const GameSetupScreen({super.key, this.mode = GameMode.solo});

  final GameMode mode;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => GameSetupViewModel(mode: mode),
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

  void _onStart(GameSetupViewModel vm) {
    final config = vm.start();
    if (config == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${config.category.name} Â· ${config.difficulty.label} Â· '
              '${config.questionCount} questions',
        ),
      ),
    );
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
    final spacing = context.spacing;
    final textTheme = Theme.of(context).textTheme;

    final categorySection = SetupSection(
      title: 'Category',
      child: CategoryPicker(
        categories: vm.categories,
        selected: vm.category,
        onSelected: vm.selectCategory,
      ),
    );

    final difficultySection = SetupSection(
      title: 'Difficulty',
      child: DifficultySelector(
        selected: vm.difficulty,
        onChanged: vm.selectDifficulty,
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
      onPressed: () => _onStart(vm),
      icon: const Icon(Icons.play_arrow_rounded),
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
                      padding: EdgeInsets.all(spacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _spaced([
                          categorySection,
                          difficultySection,
                          countSection,
                          ?playersSection,
                        ], spacing.lg),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(spacing.md),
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
                    padding: EdgeInsets.all(spacing.lg),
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
                          padding: EdgeInsets.all(spacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _spaced([
                              difficultySection,
                              countSection,
                              ?playersSection,
                            ], spacing.lg),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(spacing.lg),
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