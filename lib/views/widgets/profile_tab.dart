import 'package:flutter/material.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/sample_data/leaderboard_sample_data.dart';
import 'package:quizrena/views/screens/settings/settings_screen.dart';
import 'package:quizrena/views/widgets/accuracy_bar.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, this.nickname = 'Player1'});

  final String nickname;

  @override
  Widget build(BuildContext context) {
    // MediaQuery tells us the screen size right now
    final width = MediaQuery.of(context).size.width;

    if (width >= Breakpoints.tablet) {
      return _buildWideLayout(context);
    }
    return _buildPhoneLayout(context);
  }

  // Phone: everything in one scrolling column
  Widget _buildPhoneLayout(BuildContext context) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        _buildHeader(context),
        const SizedBox(height: AppSpacing.md),
        _buildCategoryAccuracy(context),
        const SizedBox(height: AppSpacing.md),
        _buildRecentAccuracy(context),
        const SizedBox(height: AppSpacing.md),
        _buildHistory(context),
        const SizedBox(height: AppSpacing.md),
        _buildSettingsEntry(context),
      ],
    );
  }

  // Tablet / landscape: profile and charts on the left, history on the right
  Widget _buildWideLayout(BuildContext context) {
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(
              children: [
                _buildHeader(context),
                const SizedBox(height: AppSpacing.md),
                _buildCategoryAccuracy(context),
                const SizedBox(height: AppSpacing.md),
                _buildRecentAccuracy(context),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: ListView(
              children: [
                _buildHistory(context),
                const SizedBox(height: AppSpacing.md),
                _buildSettingsEntry(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Avatar with initials + nickname
  Widget _buildHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: colors.primaryContainer,
              child: Text(
                nickname.substring(0, 1).toUpperCase(),
                style: textTheme.headlineSmall?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nickname, style: textTheme.titleLarge),
                  Text('Quizrena player', style: textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Chart 1: accuracy per category (bars)
  Widget _buildCategoryAccuracy(BuildContext context) {
    return _buildSection(
      context,
      'Accuracy by category',
      Column(
        children: [
          for (final item in categoryAccuracy)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AccuracyBar(
                label: item['category']!,
                percent: int.parse(item['percent']!),
              ),
            ),
        ],
      ),
    );
  }

  // Chart 2: accuracy over the last matches (columns, height = percent)
  Widget _buildRecentAccuracy(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return _buildSection(
      context,
      'Accuracy over the last 5 matches',
      SizedBox(
        height: 150,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final item in recentAccuracy)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('${item['percent']}%', style: textTheme.labelSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Container(
                      height: double.parse(item['percent']!),
                      margin: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusSm,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(item['match']!, style: textTheme.labelSmall),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Match history list
  Widget _buildHistory(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _buildSection(
      context,
      'Match history',
      Column(
        children: [
          for (final match in matchHistory)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text(match['title']!),
              subtitle: Text(match['date']!),
              trailing: Text(match['score']!, style: textTheme.titleMedium),
            ),
        ],
      ),
    );
  }

  // Settings entry
  Widget _buildSettingsEntry(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.settings),
        title: const Text('Settings'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (BuildContext context) => const SettingsScreen(),
            ),
          );
        },
      ),
    );
  }

  // A titled card used by the sections above
  Widget _buildSection(BuildContext context, String title, Widget child) {
    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}
