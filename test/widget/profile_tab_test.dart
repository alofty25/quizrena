import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';
import 'package:quizrena/views/widgets/profile_tab.dart';

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({
    this.categories = const <CategoryAccuracy>[],
    this.recent = const <AccuracyPoint>[],
    this.history = const <MatchSummary>[],
  });

  final List<CategoryAccuracy> categories;
  final List<AccuracyPoint> recent;
  final List<MatchSummary> history;

  @override
  Future<List<CategoryAccuracy>> getCategoryAccuracy({
    String? playerId,
  }) async => categories;

  @override
  Future<List<AccuracyPoint>> getRecentAccuracy({String? playerId}) async =>
      recent;

  @override
  Future<List<MatchSummary>> getHistory({String? playerId}) async => history;

  @override
  Future<List<MatchAnswerRecord>> getReview(String participantId) async =>
      <MatchAnswerRecord>[];

  @override
  Future<void> createProfile({
    required String uid,
    required String nickname,
  }) async {}
}

Future<void> pumpTab(
  WidgetTester tester, {
  ProfileRepository? repository,
}) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  Widget app = const MaterialApp(
    home: Scaffold(body: ProfileTab(nickname: 'Sohila')),
  );
  if (repository != null) {
    // The provider sits above MaterialApp, like in the real app
    app = Provider<ProfileRepository>.value(value: repository, child: app);
  }
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without matches the tab shows empty states', (tester) async {
    await pumpTab(tester);

    expect(find.text('Sohila'), findsOneWidget);
    expect(find.text('Play a game to see your accuracy'), findsOneWidget);
    expect(find.text('Play a game to see how you improve'), findsOneWidget);
    expect(find.text('Play a game to see your match history'), findsOneWidget);
  });

  testWidgets('it shows accuracy and history from the repository', (
    tester,
  ) async {
    final FakeProfileRepository repository = FakeProfileRepository(
      categories: const <CategoryAccuracy>[
        CategoryAccuracy(category: 'Science', correct: 1, total: 2),
      ],
      recent: <AccuracyPoint>[
        AccuracyPoint(
          finishedAt: DateTime(2026, 12, 10),
          correct: 8,
          total: 10,
        ),
      ],
      history: <MatchSummary>[
        MatchSummary(
          matchId: 'm1',
          participantId: 'p1',
          mode: 'solo',
          category: 'Science',
          score: 70,
          correctCount: 7,
          questionCount: 10,
          finishedAt: DateTime(2026, 12, 10, 9),
        ),
      ],
    );

    await pumpTab(tester, repository: repository);

    expect(find.text('Science'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('Solo · Science'), findsOneWidget);
    expect(find.text('70 pts'), findsOneWidget);
    expect(find.textContaining('7/10 correct'), findsOneWidget);
  });
  testWidgets('tapping a match opens its review', (tester) async {
    final FakeProfileRepository repository = FakeProfileRepository(
      history: <MatchSummary>[
        MatchSummary(
          matchId: 'm1',
          participantId: 'p1',
          mode: 'solo',
          category: 'Science',
          score: 70,
          correctCount: 7,
          questionCount: 10,
          finishedAt: DateTime(2026, 12, 10, 9),
        ),
      ],
    );
    await pumpTab(tester, repository: repository);

    await tester.tap(find.text('Solo · Science'));
    await tester.pumpAndSettle();

    // The fake has no saved answers, so the review shows its empty message
    expect(find.text('No answers were saved for this match.'), findsOneWidget);
  });
}
