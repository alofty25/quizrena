import 'package:flutter/material.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/views/screens/results/widgets/player_ranking_list.dart';
import 'package:quizrena/views/screens/results/widgets/results_actions.dart';
import 'package:quizrena/views/screens/results/widgets/review_list_item.dart';
import 'package:quizrena/views/screens/results/widgets/score_summary_card.dart';

typedef PlayerScore = ({String name, int score});

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({
    super.key,
    required this.records,
    required this.score,
    required this.totalTimeSeconds,
    this.players,
  });

  final List<MatchAnswerRecord> records;
  final int score;
  final int totalTimeSeconds;

  // Only set in pass-and-play
  final List<PlayerScore>? players;

  int get _correctCount => records.where((r) => r.isCorrect).length;

  int get _bestStreak {
    var best = 0;
    var current = 0;
    for (final record in records) {
      current = record.isCorrect ? current + 1 : 0;
      if (current > best) best = current;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Results')),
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
    );
  }

  // Phone: one scrolling column, actions pinned at the bottom
  Widget _buildPhoneLayout(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            key: const PageStorageKey('results-phone'),
            slivers: [
              SliverPadding(
                padding: AppSpacing.pagePadding,
                sliver: SliverToBoxAdapter(child: _buildSummary()),
              ),
              if (players != null)
                SliverPadding(
                  padding: AppSpacing.horizontal(AppSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: PlayerRankingList(players: players!),
                  ),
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
                  itemCount: records.length,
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

  // Tablet / landscape: summary on the left, review on the right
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
              child: Column(
                children: [
                  _buildSummary(),
                  if (players != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    PlayerRankingList(players: players!),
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
                    itemCount: records.length,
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
      score: score,
      correctCount: _correctCount,
      totalQuestions: records.length,
      totalTimeSeconds: totalTimeSeconds,
      bestStreak: _bestStreak,
    );
  }

  Widget _buildReviewHeader(BuildContext context) {
    return Text('Review', style: Theme.of(context).textTheme.titleLarge);
  }

  Widget _buildReviewItem(BuildContext context, int index) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ReviewListItem(record: records[index]),
    );
  }

  Widget _buildActions(BuildContext context) {
    return ResultsActions(
      onPlayAgain: () {}, // restarts the match once GameViewModel is wired
      onHome: () => Navigator.of(context).popUntil((route) => route.isFirst),
      onSendChallenge: () {}, // challenge links come in a later sprint
    );
  }
}
