import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/repositories/match_repository.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/sync_view_model.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';

class _FakeSync extends ChangeNotifier implements SyncViewModel {
  @override
  int waitingCount = 0;

  @override
  bool isUploading = false;

  int retries = 0;
  int syncs = 0;

  void show({required int waiting, bool uploading = false}) {
    waitingCount = waiting;
    isUploading = uploading;
    notifyListeners();
  }

  @override
  Future<void> retryNow() async => retries++;

  @override
  Future<void> sync({bool ignoreWait = false}) async => syncs++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMatches implements MatchRepository {
  int saved = 0;

  @override
  Future<SavedMatchResult> saveSoloMatch({
    required String playerId,
    required String displayName,
    required List<MatchAnswerRecord> records,
    required int score,
    required int bestStreak,
    bool isGuest = false,
    bool usedFiftyFifty = false,
    bool usedSkip = false,
    int? categoryId,
    String? difficulty,
    DateTime? startedAt,
  }) async {
    saved++;
    return const SavedMatchResult(
      matchId: 'm',
      participantId: 'p',
      weekKey: '2026-W51',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeSync sync;
  late _FakeMatches matches;

  setUp(() {
    sync = _FakeSync();
    matches = _FakeMatches();
  });

  final List<MatchAnswerRecord> records = buildSampleRecords(10);
  final Map<String, Widget> screens = {
    'Home': const HomeScreen(),
    'Results': ResultsScreen(
      records: records,
      score: sampleScore(records),
      totalTimeSeconds: sampleTotalTime(records),
    ),
  };

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(400, 800),
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SyncViewModel>.value(value: sync),
          ChangeNotifierProvider<ThemeViewModel>(
            create: (_) => ThemeViewModel(),
          ),
          ChangeNotifierProvider<AuthSessionViewModel>(
            create: (_) =>
                AuthSessionViewModel()..markAuthenticated(userId: 'uid-1'),
          ),
          Provider<MatchRepository>.value(value: matches),
        ],
        child: MaterialApp(theme: theme ?? AppTheme.lightTheme, home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final MapEntry<String, Widget> screen in screens.entries) {
    testWidgets('${screen.key} shows waiting scores and retries on tap', (
      WidgetTester tester,
    ) async {
      await pump(tester, screen.value);
      expect(find.textContaining('waiting to upload'), findsNothing);

      sync.show(waiting: 3);
      await tester.pumpAndSettle();
      await tester.tap(find.text('3 scores waiting to upload'));
      expect(sync.retries, 1);

      sync.show(waiting: 3, uploading: true);
      await tester.pump();
      expect(find.text('Uploading 3 scores...'), findsOneWidget);
      await tester.tap(find.text('Uploading 3 scores...'));
      expect(sync.retries, 1, reason: 'already uploading');

      sync.show(waiting: 0);
      await tester.pumpAndSettle();
      expect(find.textContaining('score waiting'), findsNothing);
      expect(find.textContaining('Uploading'), findsNothing);
    });

    testWidgets('${screen.key} shows it on a tablet in the dark theme', (
      WidgetTester tester,
    ) async {
      sync.waitingCount = 1;
      await pump(
        tester,
        screen.value,
        size: const Size(1000, 700),
        theme: AppTheme.darkTheme,
      );

      expect(find.text('1 score waiting to upload'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Results starts a sync after saving the match', (
    WidgetTester tester,
  ) async {
    await pump(tester, screens['Results']!);

    expect(matches.saved, 1);
    expect(sync.syncs, 1);
  });
}
