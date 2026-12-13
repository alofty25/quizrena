import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';
import 'package:quizrena/views/screens/results/widgets/fireworks_overlay.dart';
import 'package:quizrena/views/screens/results/widgets/player_ranking_list.dart';
import 'package:quizrena/views/screens/results/widgets/review_list_item.dart';

const Size _phone = Size(400, 800);
const Size _tablet = Size(1000, 700);

Future<void> _pump(
  WidgetTester tester, {
  Size size = _phone,
  int questions = 10,
  List<PlayerScore>? players,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final records = buildSampleRecords(questions);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      home: ResultsScreen(
        records: records,
        score: sampleScore(records),
        totalTimeSeconds: sampleTotalTime(records),
        players: players,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone shows summary and review in one column', (tester) async {
    await _pump(tester);

    expect(find.text('Final score'), findsOneWidget);
    expect(find.text('Review'), findsOneWidget);
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Review')).dy,
      greaterThan(tester.getTopLeft(find.text('Final score')).dy),
    );
  });

  testWidgets('tablet shows summary and review side by side', (tester) async {
    await _pump(tester, size: _tablet);

    expect(find.byType(CustomScrollView), findsNothing);
    expect(
      tester.getTopLeft(find.text('Review')).dx,
      greaterThan(tester.getTopRight(find.text('Final score')).dx),
    );
    expect(find.text('Play again'), findsOneWidget);
  });

  testWidgets('scrolls to question 50 without errors', (tester) async {
    await _pump(tester, questions: 50);

    final last = find.text('50');
    await tester.scrollUntilVisible(
      last,
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(last, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ranking ends up in score order', (tester) async {
    await _pump(tester, players: samplePlayers);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }

    final names = [...samplePlayers]
      ..sort((a, b) => b.score.compareTo(a.score));
    final tops = [
      for (final player in names) tester.getTopLeft(find.text(player.name)).dy,
    ];

    expect(tops, [...tops]..sort());
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  testWidgets('fireworks play once the winner is revealed', (tester) async {
    await _pump(tester, players: samplePlayers);
    expect(find.byType(FireworksOverlay), findsNothing);

    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.byType(FireworksOverlay), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(FireworksOverlay), findsNothing);
  });

  testWidgets('solo mode hides the ranking', (tester) async {
    await _pump(tester);

    expect(find.byType(PlayerRankingList), findsNothing);
  });

  testWidgets('dark theme builds without errors', (tester) async {
    await _pump(tester, theme: AppTheme.darkTheme, players: samplePlayers);
    await tester.pump(const Duration(seconds: 10));

    expect(tester.takeException(), isNull);
  });

  testWidgets('each answer state shows its icon', (tester) async {
    await _pump(tester, size: const Size(1000, 2400));

    Finder inReview(IconData icon) => find.descendant(
      of: find.byType(ReviewListItem),
      matching: find.byIcon(icon),
    );

    expect(inReview(Icons.check), findsWidgets);
    expect(inReview(Icons.close), findsWidgets);
    expect(inReview(Icons.skip_next), findsWidgets);
    expect(inReview(Icons.timer_off), findsWidgets);
  });

  testWidgets('review item displays 50/50 badge when lifeline was used', (
    tester,
  ) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final base = buildSampleRecords(1).first;
    final withLifeline = MatchAnswerRecord(
      questionId: base.questionId,
      question: base.question,
      questionNumber: 1,
      chosenAnswer: base.question.correctAnswer,
      isCorrect: true,
      timeTakenSeconds: 4,
      pointsEarned: 137,
      wasSkipped: false,
      usedFiftyFifty: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ResultsScreen(
          records: [withLifeline],
          score: 137,
          totalTimeSeconds: 4,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('50/50'), findsOneWidget);
  });
}
