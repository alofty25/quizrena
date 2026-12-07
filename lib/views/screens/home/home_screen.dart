import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/game_mode.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';
import 'package:quizrena/views/widgets/daily_challenge_card.dart';
import 'package:quizrena/views/widgets/game_mode_card.dart';
import 'package:quizrena/views/widgets/streak_indicator.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quizrena'),
        actions: [
          IconButton(
            // Persists the choice via ThemeViewModel (docs/style_guide.md).
            onPressed: () => context.read<ThemeViewModel>().toggleLightDark(),
            icon: const Icon(Icons.brightness_6),
            tooltip: 'Toggle theme',
          ),
          IconButton(
            onPressed: () {}, // settings screen comes later
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
          ),
        ],
      ),
      body: SafeArea(
        // LayoutBuilder tells us how wide the screen is right now
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= Breakpoints.tablet) {
              return _buildWideLayout(context);
            }
            return _buildPhoneLayout(context);
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {}, // voice commands wired in Sprint 3
        tooltip: 'Voice command',
        child: const Icon(Icons.mic),
      ),
    );
  }

  // Phone: everything in one scrolling column
  Widget _buildPhoneLayout(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        const DailyChallengeCard(),
        const SizedBox(height: AppSpacing.sm),
        const StreakIndicator(days: 3),
        const SizedBox(height: AppSpacing.md),
        Text('Game modes', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        for (final mode in gameModes)
          SizedBox(height: 140, child: GameModeCard(mode: mode)),
        const SizedBox(height: AppSpacing.md),
        _buildEntryPoints(context),
      ],
    );
  }

  // Tablet / landscape: challenge + streak on the left,
  // 2x2 grid of game modes on the right
  Widget _buildWideLayout(BuildContext context) {
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: ListView(
              children: [
                const DailyChallengeCard(),
                const SizedBox(height: AppSpacing.sm),
                const StreakIndicator(days: 3),
                const SizedBox(height: AppSpacing.md),
                _buildEntryPoints(context),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 3,
            child: GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 1.4,
              children: [
                for (final mode in gameModes) GameModeCard(mode: mode),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Entry points to the other screens
  Widget _buildEntryPoints(BuildContext context) {
    return Column(
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.leaderboard),
            title: const Text('Leaderboards & Profile'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {}, // navigation comes in Sprint 2
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.library_books),
            title: const Text('Question Packs'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {}, // navigation comes in Sprint 2
          ),
        ),
        // Temporary links to preview the results screen
        Card(
          child: ListTile(
            leading: const Icon(Icons.emoji_events),
            title: const Text('Results preview (solo)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openResults(context),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.groups),
            title: const Text('Results preview (pass & play)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openResults(context, players: samplePlayers),
          ),
        ),
      ],
    );
  }

  void _openResults(BuildContext context, {List<PlayerScore>? players}) {
    final records = buildSampleRecords(50);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(
          records: records,
          score: sampleScore(records),
          totalTimeSeconds: sampleTotalTime(records),
          players: players,
        ),
      ),
    );
  }
}
