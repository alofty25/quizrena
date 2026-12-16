import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';
import 'package:quizrena/views/screens/results/widgets/review_list_item.dart';

/// The answers of a finished match, opened from the Profile match history.
class MatchReviewScreen extends StatefulWidget {
  const MatchReviewScreen({super.key, required this.match});

  final MatchSummary match;

  @override
  State<MatchReviewScreen> createState() => _MatchReviewScreenState();
}

class _MatchReviewScreenState extends State<MatchReviewScreen> {
  List<MatchAnswerRecord> _records = const <MatchAnswerRecord>[];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    ProfileRepository? repository;
    try {
      repository = context.read<ProfileRepository>();
    } on ProviderNotFoundException {
      repository = null;
    }
    if (repository == null) {
      _isLoading = false;
      return;
    }

    try {
      final List<MatchAnswerRecord> records = await repository.getReview(
        widget.match.participantId,
      );
      if (!mounted) return;
      setState(() {
        _records = records;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.match.title)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _buildBody(context),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Could not load this match', style: textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(onPressed: _retry, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (_records.isEmpty) {
      return Center(
        child: Text(
          'No answers were saved for this match.',
          style: textTheme.bodyLarge,
        ),
      );
    }

    return ListView.builder(
      padding: AppSpacing.pagePadding,
      itemCount: _records.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) {
          return _buildSummary(context);
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: ReviewListItem(record: _records[index - 1], showPoints: false),
        );
      },
    );
  }

  Widget _buildSummary(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final MatchSummary match = widget.match;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Card(
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(match.dateLabel, style: textTheme.titleMedium),
                  Text('${match.score} pts', style: textTheme.bodyMedium),
                ],
              ),
              Text(
                '${match.correctCount}/${match.questionCount}',
                style: textTheme.headlineSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
