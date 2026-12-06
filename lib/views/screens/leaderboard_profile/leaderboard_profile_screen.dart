import 'package:flutter/material.dart';
import 'package:quizrena/data/sample_data/leaderboard_sample_data.dart';
import 'package:quizrena/views/widgets/challenges_tab.dart';
import 'package:quizrena/views/widgets/profile_tab.dart';
import 'package:quizrena/views/widgets/ranking_list.dart';

class LeaderboardProfileScreen extends StatefulWidget {
  const LeaderboardProfileScreen({super.key});

  @override
  State<LeaderboardProfileScreen> createState() =>
      _LeaderboardProfileScreenState();
}

class _LeaderboardProfileScreenState extends State<LeaderboardProfileScreen> {
  // Both values live in the State, so they survive rotation
  int _tab = 0; // 0 global, 1 weekly, 2 challenges, 3 profile
  bool _showSent = true; // Sent or Received inside Challenges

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

  // Keeps the lists from stretching across a wide tablet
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
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboards & Profile')),
      body: SafeArea(
        // IndexedStack shows one child and keeps the others alive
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