import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/game_mode.dart';
import 'package:quizrena/data/repositories/home_repository.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart' as setup;
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/home_view_model.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/leaderboard_profile/leaderboard_profile_screen.dart';
import 'package:quizrena/views/screens/question_packs/question_packs_screen.dart';
import 'package:quizrena/views/screens/settings/settings_screen.dart';
import 'package:quizrena/views/widgets/daily_challenge_card.dart';
import 'package:quizrena/views/widgets/game_mode_card.dart';
import 'package:quizrena/views/widgets/qiri_launcher.dart';
import 'package:quizrena/views/widgets/streak_indicator.dart';
import 'package:quizrena/views/widgets/sync_status_banner.dart';
import 'package:quizrena/views/widgets/voice_command_button.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HomeViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    // The repository is null in tests that have no database
    _viewModel = HomeViewModel(repository: context.read<HomeRepository?>());
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _handleVoiceCommand(VoiceCommandAction action) async {
    switch (action) {
      case VoiceCommandAction.playSolo:
        await RouteGuards.navigateGuarded(
          context,
          AppRoutes.gameSetup,
          arguments: const GameSetupRouteArgs(mode: setup.GameMode.solo),
          featureName: 'Solo',
          fallbackBuilder: (_) =>
              const GameSetupScreen(mode: setup.GameMode.solo),
        );
        if (mounted) {
          _viewModel.load();
        }
      case VoiceCommandAction.dailyChallenge:
        if (_viewModel.todayDailyScore != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Daily Challenge already completed today.'),
              ),
            );
          return;
        }
        await RouteGuards.navigateGuarded(
          context,
          AppRoutes.dailyChallenge,
          featureName: 'Daily Challenge',
        );
        if (mounted) {
          _viewModel.load();
        }
      case VoiceCommandAction.leaderboard:
        RouteGuards.navigateGuarded(
          context,
          AppRoutes.leaderboardProfile,
          featureName: 'Leaderboards & Profile',
          fallbackBuilder: (_) => const LeaderboardProfileScreen(),
        );
      case VoiceCommandAction.myPacks:
        RouteGuards.navigateGuarded(
          context,
          AppRoutes.questionPacks,
          featureName: 'Question Packs',
          fallbackBuilder: (_) => const QuestionPacksScreen(),
        );
      case VoiceCommandAction.settings:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (BuildContext context) => const SettingsScreen(),
          ),
        );
      case VoiceCommandAction.help:
        VoiceCommandsHelpSheet.show(context, screen: VoiceScreenContext.home);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthSessionViewModel? authSession = context
        .watch<AuthSessionViewModel?>();
    final bool isGuest = authSession?.isGuest ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quizrena'),
        actions: [
          if (isGuest)
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).pushNamed<void>(
                  AppRoutes.login,
                  arguments: const LoginRouteArgs(showBack: true),
                );
              },
              icon: const Icon(Icons.login_rounded),
              label: const Text('Sign in'),
            ),
          IconButton(
            onPressed: () => VoiceCommandsHelpSheet.show(
              context,
              screen: VoiceScreenContext.home,
            ),
            icon: const Icon(Icons.help_outline),
            tooltip: 'Voice commands',
          ),
          IconButton(
            // Persists the choice via ThemeViewModel (docs/style_guide.md).
            onPressed: () => context.read<ThemeViewModel>().toggleLightDark(),
            icon: const Icon(Icons.brightness_6),
            tooltip: 'Toggle theme',
          ),
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (BuildContext context) => const SettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
          ),
        ],
      ),
      body: SafeArea(
        // ListenableBuilder rebuilds when the view-model calls notifyListeners
        child: ListenableBuilder(
          listenable: _viewModel,
          builder: (context, child) {
            // LayoutBuilder tells us how wide the screen is right now
            return LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= Breakpoints.tablet) {
                  return _buildWideLayout(context);
                }
                return _buildPhoneLayout(context);
              },
            );
          },
        ),
      ),
      // Qiri on the far left, the voice button on the far right, same row
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: AppSpacing.horizontal(AppSpacing.md),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const QiriLauncher(),
            VoiceCommandButton(
              screen: VoiceScreenContext.home,
              onCommand: _handleVoiceCommand,
            ),
          ],
        ),
      ),
    );
  }

  // Phone: everything in one scrolling column
  Widget _buildPhoneLayout(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        const SyncStatusBanner(),
        DailyChallengeCard(todayScore: _viewModel.todayDailyScore),
        const SizedBox(height: AppSpacing.sm),
        StreakIndicator(days: _viewModel.streak),
        const SizedBox(height: AppSpacing.md),
        Text('Game modes', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        for (final mode in gameModes)
          SizedBox(
            height: 140,
            child: GameModeCard(mode: mode, onReturn: _viewModel.load),
          ),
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
                const SyncStatusBanner(),
                DailyChallengeCard(todayScore: _viewModel.todayDailyScore),
                const SizedBox(height: AppSpacing.sm),
                StreakIndicator(days: _viewModel.streak),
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
                for (final mode in gameModes)
                  GameModeCard(mode: mode, onReturn: _viewModel.load),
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
            onTap: () {
              RouteGuards.navigateGuarded(
                context,
                AppRoutes.leaderboardProfile,
                featureName: 'Leaderboards & Profile',
                fallbackBuilder: (_) => const LeaderboardProfileScreen(),
              );
            },
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.library_books),
            title: const Text('Question Packs'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              RouteGuards.navigateGuarded(
                context,
                AppRoutes.questionPacks,
                featureName: 'Question Packs',
                fallbackBuilder: (_) => const QuestionPacksScreen(),
              );
            },
          ),
        ),
      ],
    );
  }
}
