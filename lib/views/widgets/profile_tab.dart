import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/profile_view_model.dart';
import 'package:quizrena/views/screens/settings/settings_screen.dart';
import 'package:quizrena/views/widgets/accuracy_bar.dart';
import 'package:quizrena/views/screens/leaderboard_profile/match_review_screen.dart';
import 'package:quizrena/routes/app_routes.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, this.nickname});

  /// Shown instead of the signed-in nickname (used by tests and previews).
  final String? nickname;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late final ProfileViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    // The repository is missing in tests that have no database
    _viewModel = ProfileViewModel(
      repository: _readOptional<ProfileRepository>(context),
    );
    _viewModel.load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  static T? _readOptional<T>(BuildContext context) {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String nickname =
        widget.nickname ??
        _readOptional<AuthSessionViewModel>(context)?.nickname ??
        'Player';

    // ListenableBuilder rebuilds when the view-model calls notifyListeners
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (BuildContext context, Widget? child) {
        if (_viewModel.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_viewModel.hasError) {
          return _buildError(context);
        }
        // MediaQuery tells us the screen size right now
        final double width = MediaQuery.of(context).size.width;
        if (width >= Breakpoints.tablet) {
          return _buildWideLayout(context, nickname);
        }
        return _buildPhoneLayout(context, nickname);
      },
    );
  }

  // Phone: everything in one scrolling column
  Widget _buildPhoneLayout(BuildContext context, String nickname) {
    return ListView(
      padding: AppSpacing.pagePadding,
      children: [
        _buildHeader(context, nickname),
        const SizedBox(height: AppSpacing.md),
        _buildCategoryAccuracy(context),
        const SizedBox(height: AppSpacing.md),
        _buildRecentAccuracy(context),
        const SizedBox(height: AppSpacing.md),
        _buildHistory(context),
        const SizedBox(height: AppSpacing.md),
        _buildSettingsEntry(context),
        const SizedBox(height: AppSpacing.md),
        _buildSignOut(context),
      ],
    );
  }

  // Tablet / landscape: profile and charts on the left, history on the right
  Widget _buildWideLayout(BuildContext context, String nickname) {
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(
              children: [
                _buildHeader(context, nickname),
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
                const SizedBox(height: AppSpacing.md),
                _buildSignOut(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Could not load your profile',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          FilledButton(
            onPressed: _viewModel.load,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  // Avatar with initials + nickname
  Widget _buildHeader(BuildContext context, String nickname) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final String initial = nickname.isEmpty
        ? '?'
        : nickname.substring(0, 1).toUpperCase();

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: colors.primaryContainer,
              child: Text(
                initial,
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
    final List<CategoryAccuracy> items = _viewModel.categories;

    return _buildSection(
      context,
      'Accuracy by category',
      items.isEmpty
          ? _buildEmptyText(context, 'Play a game to see your accuracy')
          : Column(
              children: [
                for (final CategoryAccuracy item in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AccuracyBar(
                      label: item.category,
                      percent: item.percent,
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
    final List<AccuracyPoint> points = _viewModel.recent;

    return _buildSection(
      context,
      'Accuracy over your last matches',
      points.isEmpty
          ? _buildEmptyText(context, 'Play a game to see how you improve')
          : SizedBox(
              height: 150,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final AccuracyPoint point in points)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${point.percent}%',
                            style: textTheme.labelSmall,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Container(
                            height: point.percent.toDouble(),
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
                          Text(
                            '${point.finishedAt.day}/${point.finishedAt.month}',
                            style: textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  // Match history list, newest first
  Widget _buildHistory(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final List<MatchSummary> matches = _viewModel.history;

    return _buildSection(
      context,
      'Match history',
      matches.isEmpty
          ? _buildEmptyText(context, 'Play a game to see your match history')
          : Column(
              children: [
                for (final MatchSummary match in matches)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history),
                    title: Text(match.title),
                    subtitle: Text(
                      '${match.dateLabel} · '
                      '${match.correctCount}/${match.questionCount} correct',
                    ),
                    trailing: Text(
                      '${match.score} pts',
                      style: textTheme.titleMedium,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              MatchReviewScreen(match: match),
                        ),
                      );
                    },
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

  // Sign out, shown only when someone is signed in or playing as a guest
  Widget _buildSignOut(BuildContext context) {
    final AuthSessionViewModel? session = _readOptional<AuthSessionViewModel>(
      context,
    );
    if (session == null || !session.canAccessApp) {
      return const SizedBox.shrink();
    }

    final ColorScheme colors = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(Icons.logout_rounded, color: colors.error),
        title: Text(
          'Sign out',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(color: colors.error),
        ),
        onTap: () => _confirmSignOut(context, session),
      ),
    );
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    AuthSessionViewModel session,
  ) async {
    final NavigatorState navigator = Navigator.of(context);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text('You can sign in again at any time.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sign out'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    await session.signOut();
    navigator.pushNamedAndRemoveUntil<void>(
      AppRoutes.login,
      (Route<dynamic> route) => false,
    );
  }

  Widget _buildEmptyText(BuildContext context, String message) {
    final ThemeData theme = Theme.of(context);
    return Text(
      message,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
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
