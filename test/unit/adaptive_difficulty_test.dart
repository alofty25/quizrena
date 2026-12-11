import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/core/game/adaptive_difficulty.dart';
import 'package:quizrena/core/game/difficulty_model.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/repositories/difficulty_repository.dart';
import 'package:quizrena/features/game_setup/models/difficulty.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/view_models/game_setup_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// [accuracy] 0..1, [seconds] average answer time.
RoundResult round(String difficulty, double accuracy, {double seconds = 7}) {
  return RoundResult(
    difficulty: difficulty,
    correct: (accuracy * 10).round(),
    total: 10,
    averageTimeMs: seconds * 1000,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DifficultyModel model;
  late AdaptiveDifficulty rule;

  setUpAll(() async {
    sqfliteFfiInit();
    // Loaded like the app does, so the asset must be declared in pubspec
    model = await DifficultyModel.load();
    rule = AdaptiveDifficulty(model);
  });

  group('XGBoost model', () {
    test('matches the probabilities XGBoost gave in Python', () {
      final Map<String, dynamic> cases = jsonDecode(
        File('test/fixtures/difficulty_xgb_cases.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final List<dynamic> inputs = cases['inputs'] as List<dynamic>;
      final List<dynamic> expected = cases['probabilities'] as List<dynamic>;

      for (int i = 0; i < inputs.length; i++) {
        final List<double> got = model.probabilities([
          for (final dynamic v in inputs[i] as List<dynamic>)
            (v as num).toDouble(),
        ]);
        final List<dynamic> want = expected[i] as List<dynamic>;
        for (int c = 0; c < 3; c++) {
          expect(got[c], closeTo((want[c] as num).toDouble(), 1e-5));
        }
      }
    });

    test('probabilities sum to 1', () {
      final List<double> p = model.probabilities([0.5, 8, 1, 2]);
      expect(p, hasLength(3));
      expect(p.reduce((a, b) => a + b), closeTo(1, 1e-9));
    });

    test('faster answers make hard more likely', () {
      final double fast = model.probabilities([0.7, 3, 1, 2])[2];
      final double slow = model.probabilities([0.7, 14, 1, 2])[2];
      expect(fast, greaterThan(slow));
    });

    test('better accuracy makes hard more likely', () {
      final double good = model.probabilities([0.9, 7, 1, 3])[2];
      final double bad = model.probabilities([0.4, 7, 1, 3])[2];
      expect(good, greaterThan(bad));
    });
  });

  group('adaptive difficulty', () {
    test('starts at medium with no rounds', () {
      final decision = rule.next([]);
      expect(decision.difficulty, 'medium');
      expect(decision.reason, contains('No rounds yet'));
    });

    test('one round is not enough to change', () {
      final decision = rule.next([round('medium', 1.0, seconds: 2)]);
      expect(decision.difficulty, 'medium');
      expect(decision.reason, contains('1 more round'));
    });

    test('a run of good rounds moves up', () {
      final decision = rule.next([
        round('medium', 0.9, seconds: 5),
        round('medium', 0.8, seconds: 5),
        round('medium', 0.9, seconds: 5),
      ]);
      expect(decision.difficulty, 'hard');
      expect(decision.reason, startsWith('Up to Hard'));
      expect(decision.reason, contains('87% correct'));
      expect(decision.reason, contains('% sure'));
    });

    test('a run of bad rounds moves down', () {
      final decision = rule.next([
        round('medium', 0.3, seconds: 12),
        round('medium', 0.3, seconds: 11),
      ]);
      expect(decision.difficulty, 'easy');
      expect(decision.reason, startsWith('Down to Easy'));
    });

    test('average rounds stay', () {
      final decision = rule.next([
        round('medium', 0.6, seconds: 9),
        round('medium', 0.7, seconds: 9),
      ]);
      expect(decision.difficulty, 'medium');
      expect(decision.reason, startsWith('Staying at Medium'));
    });

    test('never goes above hard or below easy', () {
      expect(
        rule.next([round('hard', 1.0), round('hard', 1.0)]).difficulty,
        'hard',
      );
      expect(
        rule.next([round('easy', 0.0), round('easy', 0.0)]).difficulty,
        'easy',
      );
    });

    test('moves one level at a time', () {
      final decision = rule.next([
        round('hard', 0.0, seconds: 15),
        round('hard', 0.0, seconds: 15),
        round('hard', 0.0, seconds: 15),
      ]);
      expect(decision.difficulty, 'medium');
    });

    test('only rounds at the current level count', () {
      // Just moved up to hard after great medium rounds: wait for hard rounds
      final decision = rule.next([
        round('hard', 0.9),
        round('medium', 1.0),
        round('medium', 1.0),
      ]);
      expect(decision.difficulty, 'hard');
      expect(decision.reason, contains('1 more round'));
    });

    test('only the last window of rounds counts', () {
      final decision = rule.next([
        round('medium', 0.9, seconds: 5),
        round('medium', 0.9, seconds: 5),
        round('medium', 0.9, seconds: 5),
        round('medium', 0.0),
        round('medium', 0.0),
      ]);
      expect(decision.difficulty, 'hard');
    });

    test('rounds without answers are ignored', () {
      final decision = rule.next([
        const RoundResult(
          difficulty: 'hard',
          correct: 0,
          total: 0,
          averageTimeMs: 0,
        ),
      ]);
      expect(decision.difficulty, 'medium');
    });

    test('difficulty changes over a session', () {
      final List<RoundResult> history = [];
      String play(double accuracy, double seconds) {
        final String level = rule.next(history).difficulty;
        history.insert(0, round(level, accuracy, seconds: seconds));
        return rule.next(history).difficulty;
      }

      expect(play(0.9, 5), 'medium');
      expect(play(0.9, 5), 'hard');
      expect(play(0.2, 12), 'hard');
      expect(play(0.2, 12), 'medium');
    });
  });

  group('repository', () {
    late AppDatabase database;
    late DifficultyRepository repository;
    int matchCount = 0;

    setUp(() async {
      database = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      repository = DifficultyRepository(database: database, rule: rule);
      await database.categories.upsertAll([
        {'id': 9, 'name': 'General Knowledge', 'last_updated': 1},
      ]);
      await database.cachedQuestions.insertAll([
        {
          'id': 'q',
          'type': 'boolean',
          'category_id': 9,
          'difficulty': 'easy',
          'question': 'Q?',
          'correct_answer': 'True',
          'incorrect_answers': '["False"]',
        },
      ]);
    });

    tearDown(() => database.close());

    Future<void> saveRound(
      String difficulty,
      List<bool> answers, {
      String mode = 'solo',
      String status = 'finished',
      int timeMs = 5000,
      String? playerId,
    }) async {
      final String id = 'm${matchCount++}';
      await database.matches.insert({
        'id': id,
        'mode': mode,
        'difficulty': difficulty,
        'question_count': 5,
        'status': status,
        'started_at': matchCount,
        'finished_at': status == 'finished' ? matchCount : null,
      });
      await database.participants.insertAll([
        {
          'id': '$id-p',
          'match_id': id,
          'player_id': playerId,
          'seat': 1,
          'display_name': 'Me',
        },
      ]);
      await database.answers.insertAll([
        for (int i = 0; i < answers.length; i++)
          {
            'id': '$id-a$i',
            'participant_id': '$id-p',
            'question_number': i + 1,
            'cached_question_id': 'q',
            'is_correct': answers[i] ? 1 : 0,
            'time_taken_ms': timeMs,
          },
      ]);
    }

    test('reads recent solo rounds newest first', () async {
      await saveRound('easy', [false, false, false, false, false]);
      await saveRound('medium', [true, true, true, false, false]);
      await saveRound('medium', [true, true, true, true, true]);

      final rows = await database.participants.findRecentRounds();

      expect(rows, hasLength(3));
      expect(rows.first['difficulty'], 'medium');
      expect(rows.first['correct'], 5);
      expect(rows.first['total'], 5);
      expect(rows.first['average_time_ms'], 5000);
    });

    test('ignores unfinished and non-solo rounds', () async {
      await saveRound('medium', [true, true, true, true, true]);
      await saveRound('easy', [true], status: 'playing');
      await saveRound('easy', [true], mode: 'pass_and_play');

      final rows = await database.participants.findRecentRounds();

      expect(rows.map((r) => r['difficulty']), ['medium']);
    });

    test('filters by player when given', () async {
      await database.players.insert({
        'id': 'uid-1',
        'nickname': 'Ahmed',
        'is_guest': 0,
        'joined_at': 1,
      });
      await saveRound('hard', [true], playerId: 'uid-1');
      await saveRound('easy', [true]);

      final rows = await database.participants.findRecentRounds(
        playerId: 'uid-1',
      );

      expect(rows.map((r) => r['difficulty']), ['hard']);
    });

    test('suggests a harder level after good rounds', () async {
      await saveRound('medium', [true, true, true, true, false]);
      await saveRound('medium', [true, true, true, true, true]);

      final decision = await repository.suggest();

      expect(decision.difficulty, 'hard');
    });
  });

  group('game setup', () {
    late AppDatabase database;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      database = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
    });

    tearDown(() => database.close());

    GameSetupViewModel setup({GameMode mode = GameMode.solo}) {
      return GameSetupViewModel(
        mode: mode,
        difficultyRepository: DifficultyRepository(
          database: database,
          rule: rule,
        ),
      );
    }

    test('adaptive picks the difficulty and locks manual choice', () async {
      final vm = setup();
      vm.selectDifficulty(Difficulty.hard);

      await vm.setAdaptive(true);

      expect(vm.isAdaptive, isTrue);
      expect(vm.difficulty, Difficulty.medium);
      expect(vm.adaptiveReason, contains('No rounds yet'));
      vm.selectDifficulty(Difficulty.easy);
      expect(vm.difficulty, Difficulty.medium);
    });

    test('turning adaptive off gives the manual choice back', () async {
      final vm = setup();
      await vm.setAdaptive(true);
      await vm.setAdaptive(false);

      vm.selectDifficulty(Difficulty.easy);

      expect(vm.difficulty, Difficulty.easy);
      expect(vm.adaptiveReason, isNull);
    });

    test('the adaptive choice is remembered', () async {
      await setup().setAdaptive(true);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(StorageKeys.adaptiveDifficulty), isTrue);

      final vm = setup();
      await vm.loadAdaptive();

      expect(vm.isAdaptive, isTrue);
    });

    test('adaptive is only offered in solo', () {
      expect(setup().canAdapt, isTrue);
      expect(setup(mode: GameMode.passAndPlay).canAdapt, isFalse);
    });
  });
}
