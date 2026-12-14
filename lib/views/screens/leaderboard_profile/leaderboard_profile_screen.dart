import 'package:flutter/material.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/sample_data/leaderboard_sample_data.dart';
import 'package:quizrena/routes/app_router.dart';
import 'package:quizrena/views/widgets/challenges_tab.dart';
import 'package:quizrena/views/widgets/profile_tab.dart';
import 'package:quizrena/views/widgets/ranking_list.dart';
import 'package:quizrena/views/widgets/voice_command_button.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';

class LeaderboardProfileScreen extends StatefulWidget {
  const LeaderboardProfileScreen({
    super.key,
    this.initialTab = 0,
    this.challengeBanner,
  });

  static const int challengesTabIndex = 2;

  final int initialTab;
  final String? challengeBanner;

  @override
  State<LeaderboardProfileScreen> createState() =>
      _LeaderboardProfileScreenState();
}

class _LeaderboardProfileScreenState extends State<LeaderboardProfileScreen> {
  late int _tab;
  bool _showSent = true;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab.clamp(0, 3);
  }

  void _onTab(int index) {
    setState(() {
      _tab = index;
    });
  }

  void _onChallengeSwitch(bool showSent) {
    setState(() {
      _showSent = showSent;
    });
  }

  void _handleVoiceCommand(VoiceCommandAction action) {
    switch (action) {
      case VoiceCommandAction.home:
        AppRouter.goHome(context);
      case VoiceCommandAction.help:
        VoiceCommandsHelpSheet.show(
          context,
          screen: VoiceScreenContext.leaderboardProfile,
        );
      default:
        break;
    }
  }

  Widget _centered(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Leaderboards & Profile'),
        leading: canPop
            ? null
            : IconButton(
                tooltip: 'Back to Home',
                icon: const Icon(Icons.home_outlined),
                onPressed: () => AppRouter.goHome(context),
              ),
        actions: [
          IconButton(
            onPressed: () => VoiceCommandsHelpSheet.show(
              context,
              screen: VoiceScreenContext.leaderboardProfile,
            ),
            icon: const Icon(Icons.help_outline),
            tooltip: 'Voice commands',
          ),
          VoiceCommandButton(
            screen: VoiceScreenContext.leaderboardProfile,
            compact: true,
            onCommand: _handleVoiceCommand,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (widget.challengeBanner != null &&
                _tab == LeaderboardProfileScreen.challengesTabIndex)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Card(
                  color: colors.primaryContainer,
                  child: ListTile(
                    leading: Icon(
                      Icons.sports_kabaddi,
                      color: colors.onPrimaryContainer,
                    ),
                    title: Text(
                      widget.challengeBanner!,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: colors.onPrimaryContainer),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  _centered(const RankingList(entries: globalRanking)),
                  _centered(const RankingList(entries: weeklyRanking)),
                  _centered(
                    ChallengesTab(
                      showSent: _showSent,
                      onChanged: _onChallengeSwitch,
                    ),
                  ),
                  const ProfileTab(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _onTab,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.public), label: 'Global'),
          NavigationDestination(icon: Icon(Icons.date_range), label: 'Weekly'),
          NavigationDestination(
            icon: Icon(Icons.sports_kabaddi),
            label: 'Challenges',
          ),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
