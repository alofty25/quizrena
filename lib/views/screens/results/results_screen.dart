import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/repositories/match_repository.dart';
import 'package:quizrena/routes/app_router.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/routes/route_guards.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/viewmodels/sync_view_model.dart';
import 'package:quizrena/views/screens/leaderboard_profile/leaderboard_profile_screen.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/results/widgets/fireworks_overlay.dart';
import 'package:quizrena/views/screens/results/widgets/player_ranking_list.dart';
import 'package:quizrena/views/screens/results/widgets/results_actions.dart';
import 'package:quizrena/views/screens/results/widgets/review_list_item.dart';
import 'package:quizrena/views/screens/results/widgets/score_summary_card.dart';
import 'package:quizrena/views/widgets/prepare_round.dart';
import 'package:quizrena/views/widgets/sync_status_banner.dart';
import 'package:quizrena/views/widgets/voice_command_button.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';

typedef PlayerScore = ({String name, int score});

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({
    super.key,
    required this.records,
    required this.score,
    required this.totalTimeSeconds,
    this.players,
    this.playerName = 'Player 1',
    this.usedFiftyFifty = false,
    this.usedSkip = false,
    this.difficulty,
    this.onPlayAgain,
  });

  final List<MatchAnswerRecord> records;
  final int score;
  final int totalTimeSeconds;

  // Only set in pass-and-play
  final List<PlayerScore>? players;
  final String playerName;
  final bool usedFiftyFifty;
  final bool usedSkip;
  final String? difficulty;
  final VoidCallback? onPlayAgain;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  bool _showFireworks = false;
  bool _persistedSoloMatch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_persistSoloMatchIfApplicable());
    });
  }

  Future<void> _persistSoloMatchIfApplicable() async {
    if (_persistedSoloMatch || !mounted) return;
    if (widget.players != null) return;
    if (widget.records.length < 5 || widget.records.length > 50) return;

    MatchRepository? matchRepository;
    AuthSessionViewModel? authSession;
    try {
      matchRepository = Provider.of<MatchRepository?>(context, listen: false);
    } on ProviderNotFoundException {
      return;
    }
    if (matchRepository == null) return;

    // Pass-and-play rounds reach this screen without [players] too, so check
    // the game itself: only one-player rounds are saved as solo matches
    final GameViewModel? game = Provider.of<GameViewModel?>(
      context,
      listen: false,
    );
    if (game != null && game.playerNames.length > 1) return;

    try {
      authSession = Provider.of<AuthSessionViewModel?>(context, listen: false);
    } on ProviderNotFoundException {
      authSession = null;
    }

    final SyncViewModel? sync = Provider.of<SyncViewModel?>(
      context,
      listen: false,
    );

    _persistedSoloMatch = true;
    final String playerId = authSession?.userId ?? 'guest-local';
    final String displayName = authSession?.displayName ?? widget.playerName;
    final bool isGuest = authSession?.isGuest ?? true;

    try {
      await matchRepository.saveSoloMatch(
        playerId: playerId,
        displayName: displayName,
        isGuest: isGuest,
        records: widget.records,
        score: widget.score,
        bestStreak: _bestStreak,
        usedFiftyFifty: widget.usedFiftyFifty,
        usedSkip: widget.usedSkip,
        difficulty: widget.difficulty,
      );
      unawaited(sync?.sync());
    } on Object catch (error) {
      debugPrint('Failed to persist solo match result: $error');
    }
  }

  int get _correctCount => widget.records.where((r) => r.isCorrect).length;

  int get _bestStreak {
    var best = 0;
    var current = 0;
    for (final record in widget.records) {
      current = record.isCorrect ? current + 1 : 0;
      if (current > best) best = current;
    }
    return best;
  }

  void _handleVoiceCommand(VoiceCommandAction action) {
    switch (action) {
      case VoiceCommandAction.playAgain:
        _playAgain(context);
      case VoiceCommandAction.home:
        AppRouter.goHome(context);
      case VoiceCommandAction.leaderboard:
        RouteGuards.navigateGuarded(
          context,
          AppRoutes.leaderboardProfile,
          featureName: 'Leaderboards & Profile',
          fallbackBuilder: (_) => const LeaderboardProfileScreen(),
        );
      case VoiceCommandAction.help:
        VoiceCommandsHelpSheet.show(
          context,
          screen: VoiceScreenContext.results,
        );
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: const Text('Results'),
            leading: Navigator.of(context).canPop()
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
                  screen: VoiceScreenContext.results,
                ),
                icon: const Icon(Icons.help_outline),
                tooltip: 'Voice commands',
              ),
              VoiceCommandButton(
                screen: VoiceScreenContext.results,
                compact: true,
                onCommand: _handleVoiceCommand,
              ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= Breakpoints.tablet) {
                  return _buildWideLayout(context);
                }
                return _buildPhoneLayout(context);
              },
            ),
          ),
        ),
        if (_showFireworks)
          Positioned.fill(
            child: FireworksOverlay(
              onFinished: () => setState(() => _showFireworks = false),
            ),
          ),
      ],
    );
  }

  Widget _buildPhoneLayout(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            key: const PageStorageKey('results-phone'),
            slivers: [
              SliverPadding(
                padding: AppSpacing.pagePadding,
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [const SyncStatusBanner(), _buildSummary()],
                  ),
                ),
              ),
              if (widget.players != null)
                SliverPadding(
                  padding: AppSpacing.horizontal(AppSpacing.md),
                  sliver: SliverToBoxAdapter(child: _buildRanking()),
                ),
              SliverPadding(
                padding: AppSpacing.pagePadding,
                sliver: SliverToBoxAdapter(child: _buildReviewHeader(context)),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                sliver: SliverList.builder(
                  itemCount: widget.records.length,
                  itemBuilder: _buildReviewItem,
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(padding: AppSpacing.pagePadding, child: _buildActions(context)),
      ],
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    return Padding(
      padding: AppSpacing.pagePadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              key: const PageStorageKey('results-summary'),
              padding: AppSpacing.horizontal(AppSpacing.sm),
              child: Column(
                children: [
                  const SyncStatusBanner(),
                  _buildSummary(),
                  if (widget.players != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _buildRanking(),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  _buildActions(context),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildReviewHeader(context),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: ListView.builder(
                    key: const PageStorageKey('results-review'),
                    itemCount: widget.records.length,
                    itemBuilder: _buildReviewItem,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    return ScoreSummaryCard(
      score: widget.score,
      correctCount: _correctCount,
      totalQuestions: widget.records.length,
      totalTimeSeconds: widget.totalTimeSeconds,
      bestStreak: _bestStreak,
    );
  }

  Widget _buildRanking() {
    return PlayerRankingList(
      players: widget.players!,
      onWinnerRevealed: () => setState(() => _showFireworks = true),
    );
  }

  Widget _buildReviewHeader(BuildContext context) {
    return Text('Review', style: Theme.of(context).textTheme.titleLarge);
  }

  Widget _buildReviewItem(BuildContext context, int index) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ReviewListItem(record: widget.records[index]),
    );
  }

  Future<void> _playAgain(BuildContext context) async {
    if (widget.onPlayAgain != null) {
      widget.onPlayAgain!();
      return;
    }

    final GameViewModel? gameViewModel = Provider.of<GameViewModel?>(
      context,
      listen: false,
    );
    List<Question> questions =
        gameViewModel != null && gameViewModel.questions.isNotEmpty
        ? List<Question>.from(gameViewModel.questions)
        : widget.records.map((MatchAnswerRecord r) => r.question).toList();
    if (questions.isEmpty) return;

    questions = await prepareRound(context, questions);
    if (!context.mounted) return;

    if (gameViewModel != null) {
      final int secondsPerQuestion = gameViewModel.secondsPerQuestion;
      gameViewModel.reset();
      gameViewModel.startGame(
        questions: questions,
        secondsPerQuestion: secondsPerQuestion,
      );
    }

    RouteGuards.navigateGuarded(
      context,
      AppRoutes.question,
      replace: true,
      arguments: QuestionRouteArgs(
        playerName: widget.playerName,
        initialQuestions: questions,
      ),
      fallbackBuilder: (_) => QuestionScreen(
        playerName: widget.playerName,
        initialQuestions: questions,
      ),
    );
  }

  void _sendChallenge(BuildContext context) {
    RouteGuards.navigateGuarded(
      context,
      AppRoutes.challenge,
      arguments: ChallengeRouteArgs(
        score: widget.score,
        questionCount: widget.records.length,
      ),
      featureName: 'Challenges',
      fallbackBuilder: (_) => LeaderboardProfileScreen(
        initialTab: LeaderboardProfileScreen.challengesTabIndex,
        challengeBanner: 'Challenge ready! Beat ${widget.score} pts',
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return ResultsActions(
      onPlayAgain: () => _playAgain(context),
      onHome: () => AppRouter.goHome(context),
      onSendChallenge: () => _sendChallenge(context),
    );
  }
}
