import 'package:flutter/material.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/data/models/match_answer_record.dart';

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

  Widget _buildPhoneLayout(BuildContext context) {
    return const Center(child: Text('Phone layout'));
  }

  Widget _buildWideLayout(BuildContext context) {
    return const Center(child: Text('Wide layout'));
  }
}
