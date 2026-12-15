import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/datasources/remote/trivia_api.dart';
import 'package:quizrena/data/repositories/match_repository.dart';
import 'package:quizrena/data/repositories/trivia_repository.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/main.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

class _QuestionFixture {
  const _QuestionFixture({
    required this.id,
    required this.question,
    required this.correctAnswer,
    required this.incorrectAnswers,
  });

  static const String category = 'Science & Nature';
  static const int categoryId = 17;
  static const String difficulty = 'medium';

  final String id;
  final String question;
  final String correctAnswer;
  final List<String> incorrectAnswers;

  Map<String, dynamic> toOpenTdbBase64Json() {
    String b64(String s) => base64Encode(utf8.encode(s));
    return <String, dynamic>{
      'type': b64('multiple'),
      'difficulty': b64(difficulty),
      'category': b64(category),
      'question': b64(question),
      'correct_answer': b64(correctAnswer),
      'incorrect_answers': incorrectAnswers.map(b64).toList(),
    };
  }
}

const List<_QuestionFixture> _soloFixtures = <_QuestionFixture>[
  _QuestionFixture(
    id: 'itest-q1',
    question: 'Which planet is known as the Red Planet?',
    correctAnswer: 'Mars',
    incorrectAnswers: <String>['Venus', 'Mercury', 'Neptune'],
  ),
  _QuestionFixture(
    id: 'itest-q2',
    question: 'What is the chemical symbol for gold?',
    correctAnswer: 'Au',
    incorrectAnswers: <String>['Ag', 'Gd', 'Go'],
  ),
  _QuestionFixture(
    id: 'itest-q3',
    question: 'How many bones are in the adult human body?',
    correctAnswer: '206',
    incorrectAnswers: <String>['186', '226', '256'],
  ),
  _QuestionFixture(
    id: 'itest-q4',
    question: 'What gas do plants absorb from the atmosphere?',
    correctAnswer: 'Carbon Dioxide',
    incorrectAnswers: <String>['Oxygen', 'Helium', 'Argon'],
  ),
  _QuestionFixture(
    id: 'itest-q5',
    question: 'What is the hardest naturally occurring mineral?',
    correctAnswer: 'Diamond',
    incorrectAnswers: <String>['Quartz', 'Topaz', 'Corundum'],
  ),
];

class _SilentTtsService implements TtsService {
  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

class _NoOpSpeechService implements SpeechRecognitionService {
  @override
  bool get isListening => false;

  @override
  Future<bool> initialize() async => false;

  @override
  Future<bool> startListening({
    required void Function(SpeechTranscript transcript) onResult,
    void Function(bool isListening)? onListeningChanged,
    void Function(SpeechFailureReason reason, String message)? onError,
    Duration listenFor = const Duration(seconds: 8),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    return false;
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancelListening() async {}

  @override
  Future<void> dispose() async {}
}

class _GrantedMicPermissionService implements MicrophonePermissionService {
  const _GrantedMicPermissionService();

  @override
  Future<MicrophonePermissionState> checkStatus() async =>
      MicrophonePermissionState.granted;

  @override
  Future<MicrophonePermissionState> requestPermission() async =>
      MicrophonePermissionState.granted;

  @override
  Future<bool> openSettings() async => true;
}

MockClient _buildMockTriviaClient(List<_QuestionFixture> fixtures) {
  return MockClient((http.Request request) async {
    if (request.url.path.endsWith('/api_category.php')) {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'trivia_categories': <Map<String, dynamic>>[
            <String, dynamic>{'id': 17, 'name': 'Science & Nature'},
          ],
        }),
        200,
      );
    }
    if (request.url.path.endsWith('/api.php')) {
      final int amount =
          int.tryParse(request.url.queryParameters['amount'] ?? '5') ?? 5;
      final List<Map<String, dynamic>> results = fixtures
          .take(amount)
          .map((_QuestionFixture q) => q.toOpenTdbBase64Json())
          .toList();
      return http.Response(
        jsonEncode(<String, dynamic>{'response_code': 0, 'results': results}),
        200,
      );
    }
    return http.Response('Not found', 404);
  });
}

Future<void> _tapAnswerAndSubmit(WidgetTester tester, String optionText) async {
  final Finder optionFinder = find.text(optionText);
  await tester.ensureVisible(optionFinder);
  await tester.pumpAndSettle();
  await tester.tap(optionFinder);
  await tester.pumpAndSettle();

  final Finder submitFinder = find.text('Submit answer');
  await tester.ensureVisible(submitFinder);
  await tester.pumpAndSettle();
  await tester.tap(submitFinder);
  await tester.pumpAndSettle();
}

Future<List<Map<String, Object?>>> _waitForHistory(
  MatchRepository repository,
  String playerId,
) async {
  for (int attempt = 0; attempt < 40; attempt++) {
    final List<Map<String, Object?>> history = await repository.getHistory(
      playerId,
    );
    if (history.isNotEmpty) {
      return history;
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  return repository.getHistory(playerId);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late String dbPath;
  late AppDatabase database;

  setUp(() async {
    final String dir = await getDatabasesPath();
    dbPath = p.join(
      dir,
      'quizrena_itest_${DateTime.now().microsecondsSinceEpoch}.db',
    );
    await deleteDatabase(dbPath);
    database = await AppDatabase.open(path: dbPath);
  });

  tearDown(() async {
    await database.close();
    await deleteDatabase(dbPath);
  });

  testWidgets(
    'solo game with mocked API answers all questions, saves result in history, and queues score for leaderboard',
    (WidgetTester tester) async {
      final ThemeViewModel themeViewModel = ThemeViewModel();
      final SettingsViewModel settingsViewModel = SettingsViewModel();
      await settingsViewModel.setAutoReadQuestions(false);

      final AuthSessionViewModel authSession = AuthSessionViewModel(
        initialStatus: AuthStatus.authenticated,
        initialUserId: 'itest-player-mock-api',
        initialDisplayName: 'SoloTester',
      );
      final DateTime fixedNow = DateTime.utc(2026, 12, 15, 16, 0);
      final GameViewModel gameViewModel = GameViewModel(
        random: Random(7),
        clock: () => fixedNow,
        enableAutoTimer: false,
      );
      final TriviaRepository triviaRepository = TriviaRepository(
        database: database,
        api: TriviaApi(client: _buildMockTriviaClient(_soloFixtures)),
        random: Random(7),
      );
      final MatchRepository matchRepository = MatchRepository(
        database: database,
      );

      await tester.pumpWidget(
        QuizrenaApp(
          themeViewModel: themeViewModel,
          settingsViewModel: settingsViewModel,
          database: database,
          triviaRepository: triviaRepository,
          matchRepository: matchRepository,
          authSession: authSession,
          gameViewModel: gameViewModel,
          ttsService: _SilentTtsService(),
          speechService: _NoOpSpeechService(),
          permissionService: const _GrantedMicPermissionService(),
          initialRoute: AppRoutes.home,
        ),
      );
      await tester.pumpAndSettle();

      // 1. From Home, open Solo game setup
      final Finder soloCard = find.text('Solo');
      await tester.ensureVisible(soloCard);
      await tester.tap(soloCard);
      await tester.pumpAndSettle();
      expect(find.byType(GameSetupScreen), findsOneWidget);

      // 2. Set question count slider to minimum (5) and tap Start
      final Finder slider = find.byType(Slider);
      await tester.ensureVisible(slider);
      await tester.drag(slider, const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(slider).value, 5.0);

      final Finder startButton = find.text('Start');
      await tester.ensureVisible(startButton);
      await tester.tap(startButton);
      await tester.pumpAndSettle();
      expect(find.byType(QuestionScreen), findsOneWidget);

      // 3. Answer all 5 questions (Q1-Q4 correct with 50/50 on Q2, Q5 wrong)
      for (int i = 0; i < _soloFixtures.length; i++) {
        final _QuestionFixture fixture = _soloFixtures[i];
        expect(find.text(fixture.question), findsOneWidget);

        if (i == 1) {
          // Clear Q1's feedback SnackBar so the bottom lifeline bar is unobscured
          ScaffoldMessenger.of(tester.element(find.byType(QuestionScreen)))
              .clearSnackBars();
          await tester.pumpAndSettle();

          final Finder fiftyFifty = find.text('50/50');
          await tester.ensureVisible(fiftyFifty);
          await tester.tap(fiftyFifty);
          await tester.pumpAndSettle();
          expect(gameViewModel.hasUsedFiftyFifty, isTrue);
        }

        final String choice = i < 4
            ? fixture.correctAnswer
            : fixture.incorrectAnswers.first;
        await _tapAnswerAndSubmit(tester, choice);
      }

      // 4. Verify navigation to ResultsScreen
      expect(find.byType(ResultsScreen), findsOneWidget);

      // Expected score (0s elapsed per Q with enableAutoTimer: false):
      // Q1: 150, Q2: 170, Q3: 190, Q4: 210, Q5: 0 => 720
      const int expectedScore = 720;
      expect(find.text('$expectedScore'), findsWidgets);

      // 5. Verify result is persisted in local match history
      final List<Map<String, Object?>> history = await _waitForHistory(
        matchRepository,
        'itest-player-mock-api',
      );
      expect(history, hasLength(1));

      final Map<String, Object?> savedMatch = history.first;
      expect(savedMatch['mode'], 'solo');
      expect(savedMatch['status'], 'finished');
      expect(savedMatch['question_count'], 5);
      expect(savedMatch['score'], expectedScore);
      expect(savedMatch['correct_count'], 4);
      expect(savedMatch['best_streak'], 4);

      final String participantId = savedMatch['participant_id']! as String;
      final List<Map<String, Object?>> answers = await database.answers
          .findByParticipant(participantId);
      expect(answers, hasLength(5));
      expect(
        answers.map((Map<String, Object?> row) => row['is_correct']).toList(),
        <int>[1, 1, 1, 1, 0],
      );

      // 6. Verify score is queued for the leaderboard in pending_scores
      final List<Map<String, Object?>> pendingScores = await matchRepository
          .getPendingLeaderboardScores();
      expect(pendingScores, hasLength(1));
      expect(pendingScores.first['participant_id'], participantId);
      expect(pendingScores.first['status'], 'pending');
      expect(
        pendingScores.first['week_key'] as String,
        matches(RegExp(r'^\d{4}-W\d{2}$')),
      );
    },
  );

  testWidgets(
    'solo game offline with cached questions completes and saves result in history and leaderboard queue',
    (WidgetTester tester) async {
      // Pre-populate SQLite categories & cached_questions for offline play
      final int nowMs = DateTime.now().millisecondsSinceEpoch;
      await database.categories.upsertAll(<Map<String, Object?>>[
        <String, Object?>{
          'id': 17,
          'name': 'Science & Nature',
          'last_updated': nowMs,
        },
      ]);
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        for (final _QuestionFixture q in _soloFixtures)
          <String, Object?>{
            'id': q.id,
            'type': 'multiple',
            'category_id': _QuestionFixture.categoryId,
            'difficulty': _QuestionFixture.difficulty,
            'question': q.question,
            'correct_answer': q.correctAnswer,
            'incorrect_answers': jsonEncode(q.incorrectAnswers),
          },
      ]);

      // MockClient always fails to force TriviaRepository onto cached SQLite rows
      final MockClient offlineClient = MockClient(
        (http.Request _) async => throw http.ClientException('offline'),
      );

      final ThemeViewModel themeViewModel = ThemeViewModel();
      final SettingsViewModel settingsViewModel = SettingsViewModel();
      await settingsViewModel.setAutoReadQuestions(false);

      final AuthSessionViewModel authSession = AuthSessionViewModel(
        initialStatus: AuthStatus.authenticated,
        initialUserId: 'itest-player-offline',
        initialDisplayName: 'OfflineSolo',
      );
      final DateTime fixedNow = DateTime.utc(2026, 12, 15, 16, 0);
      final GameViewModel gameViewModel = GameViewModel(
        random: Random(9),
        clock: () => fixedNow,
        enableAutoTimer: false,
      );
      final TriviaRepository triviaRepository = TriviaRepository(
        database: database,
        api: TriviaApi(client: offlineClient),
        random: Random(9),
      );
      final MatchRepository matchRepository = MatchRepository(
        database: database,
      );

      await tester.pumpWidget(
        QuizrenaApp(
          themeViewModel: themeViewModel,
          settingsViewModel: settingsViewModel,
          database: database,
          triviaRepository: triviaRepository,
          matchRepository: matchRepository,
          authSession: authSession,
          gameViewModel: gameViewModel,
          ttsService: _SilentTtsService(),
          speechService: _NoOpSpeechService(),
          permissionService: const _GrantedMicPermissionService(),
          initialRoute: AppRoutes.gameSetup,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GameSetupScreen), findsOneWidget);

      // Select 5 questions and start offline solo match
      final Finder slider = find.byType(Slider);
      await tester.ensureVisible(slider);
      await tester.drag(slider, const Offset(-500, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.byType(QuestionScreen), findsOneWidget);
      expect(triviaRepository.isOffline, isTrue);

      // Answer all 5 cached questions correctly
      final Map<String, String> correctByQuestion = <String, String>{
        for (final _QuestionFixture q in _soloFixtures)
          q.question: q.correctAnswer,
      };
      for (int i = 0; i < 5; i++) {
        final String currentText = gameViewModel.currentQuestion!.question;
        final String correct = correctByQuestion[currentText]!;
        await _tapAnswerAndSubmit(tester, correct);
      }

      expect(find.byType(ResultsScreen), findsOneWidget);

      // 5 consecutive correct at 0s elapsed: 150 + 170 + 190 + 210 + 230 = 950
      const int expectedScore = 950;
      final List<Map<String, Object?>> history = await _waitForHistory(
        matchRepository,
        'itest-player-offline',
      );
      expect(history, hasLength(1));
      expect(history.first['score'], expectedScore);
      expect(history.first['correct_count'], 5);
      expect(history.first['best_streak'], 5);

      final List<Map<String, Object?>> pendingScores = await matchRepository
          .getPendingLeaderboardScores();
      expect(pendingScores, hasLength(1));
      expect(
        pendingScores.first['participant_id'],
        history.first['participant_id'],
      );
      expect(pendingScores.first['status'], 'pending');
    },
  );
}
