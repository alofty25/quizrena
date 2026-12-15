import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/repositories/match_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Question _question(int index) {
  return Question.fromJson(<String, dynamic>{
    'category': 'Science & Nature',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Solo persistence question #$index?',
    'correct_answer': 'Correct $index',
    'incorrect_answers': <String>[
      'Wrong ${index}A',
      'Wrong ${index}B',
      'Wrong ${index}C',
    ],
  }, random: Random(50 + index));
}

List<MatchAnswerRecord> _records(int count) {
  return <MatchAnswerRecord>[
    for (int i = 0; i < count; i++)
      MatchAnswerRecord(
        questionId: _question(i + 1).id,
        question: _question(i + 1),
        questionNumber: i + 1,
        chosenAnswer: i < count - 1
            ? _question(i + 1).correctAnswer
            : _question(i + 1).incorrectAnswers.first,
        isCorrect: i < count - 1,
        timeTakenSeconds: 3,
        pointsEarned: i < count - 1 ? 140 : 0,
        wasSkipped: false,
        usedFiftyFifty: i == 0,
      ),
  ];
}

void main() {
  late AppDatabase database;
  late MatchRepository repository;
  DateTime now = DateTime.utc(2026, 12, 15, 16, 0);

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    now = DateTime.utc(2026, 12, 15, 16, 0);
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repository = MatchRepository(database: database, clock: () => now);
  });

  tearDown(() => database.close());

  group('MatchRepository - solo match history & leaderboard queue', () {
    test('saves finished solo match, answers, and enqueues pending leaderboard score', () async {
      final List<MatchAnswerRecord> records = _records(5);

      final SavedMatchResult saved = await repository.saveSoloMatch(
        playerId: 'uid-solo-1',
        displayName: 'Mirrile',
        records: records,
        score: 580,
        bestStreak: 4,
        usedFiftyFifty: true,
        usedSkip: false,
        difficulty: 'medium',
      );

      final List<Map<String, Object?>> history = await repository.getHistory(
        'uid-solo-1',
      );
      expect(history, hasLength(1));
      expect(history.first['id'], saved.matchId);
      expect(history.first['mode'], 'solo');
      expect(history.first['status'], 'finished');
      expect(history.first['question_count'], 5);
      expect(history.first['difficulty'], 'medium');
      expect(history.first['score'], 580);
      expect(history.first['correct_count'], 4);
      expect(history.first['best_streak'], 4);

      final List<Map<String, Object?>> answers = await database.answers
          .findByParticipant(saved.participantId);
      expect(answers, hasLength(5));
      expect(
        answers.map((Map<String, Object?> r) => r['question_number']).toList(),
        <int>[1, 2, 3, 4, 5],
      );
      expect(answers.first['is_correct'], 1);
      expect(answers.last['is_correct'], 0);

      final List<Map<String, Object?>> queued = await repository
          .getPendingLeaderboardScores();
      expect(queued, hasLength(1));
      expect(queued.first['participant_id'], saved.participantId);
      expect(queued.first['status'], 'pending');
      expect(queued.first['week_key'], '2026-W51');
      expect(queued.first['attempts'], 0);
    });

    test('returns history newest-first across multiple solo games', () async {
      await repository.saveSoloMatch(
        playerId: 'uid-solo-2',
        displayName: 'Ahmed',
        records: _records(5),
        score: 400,
        bestStreak: 2,
      );

      now = now.add(const Duration(minutes: 10));
      await repository.saveSoloMatch(
        playerId: 'uid-solo-2',
        displayName: 'Ahmed',
        records: _records(5),
        score: 650,
        bestStreak: 4,
      );

      final List<Map<String, Object?>> history = await repository.getHistory(
        'uid-solo-2',
      );
      expect(
        history.map((Map<String, Object?> r) => r['score']).toList(),
        <int>[650, 400],
      );
      expect(await database.pendingScores.countWaiting(), 2);
    });

    test('two matches finished at the same moment get different ids', () async {
      Future<SavedMatchResult> save(MatchRepository phone) =>
          phone.saveSoloMatch(
            playerId: 'uid-solo-4',
            displayName: 'Ahmed',
            records: _records(5),
            score: 400,
            bestStreak: 2,
          );

      final SavedMatchResult first = await save(repository);
      // A new repository, like a second phone or an app restart
      final SavedMatchResult second = await save(
        MatchRepository(database: database, clock: () => now),
      );

      expect(first.matchId, isNot(second.matchId));
      expect(first.participantId, isNot(second.participantId));
    });

    test('rejects invalid question counts outside [5, 50]', () async {
      await expectLater(
        () => repository.saveSoloMatch(
          playerId: 'uid-solo-3',
          displayName: 'Tester',
          records: _records(4),
          score: 100,
          bestStreak: 1,
        ),
        throwsArgumentError,
      );
    });

    test(
      'isoWeekKey formats standard and year-boundary UTC dates accurately',
      () {
        expect(
          MatchRepository.isoWeekKey(DateTime.utc(2026, 12, 15)),
          '2026-W51',
        );
        expect(
          MatchRepository.isoWeekKey(DateTime.utc(2026, 1, 1)),
          '2026-W01',
        );
        expect(
          MatchRepository.isoWeekKey(DateTime.utc(2026, 12, 31)),
          '2026-W53',
        );
      },
    );
  });

  group('MatchRepository - challenges', () {
    Future<SavedMatchResult> attempt(
      int score, {
      String challengeId = 'challenge-1',
      String playerId = 'uid-1',
      String displayName = 'Mona',
    }) {
      return repository.saveChallengeMatch(
        challengeId: challengeId,
        playerId: playerId,
        displayName: displayName,
        records: _records(5),
        score: score,
        bestStreak: 4,
      );
    }

    test('saves the first attempt and queues its result', () async {
      final SavedMatchResult saved = await attempt(580);

      expect(saved.isRepeat, isFalse);
      final Map<String, Object?> match = (await database.matches.findById(
        saved.matchId,
      ))!;
      expect(match['mode'], 'challenge');
      expect(match['challenge_id'], 'challenge-1');
      expect(await database.pendingScores.countWaiting(), 1);
    });

    test('a second attempt does not change the recorded result', () async {
      final SavedMatchResult first = await attempt(300);
      now = now.add(const Duration(days: 8));
      final SavedMatchResult second = await attempt(900);

      expect(second.isRepeat, isTrue);
      expect(second.matchId, first.matchId);
      expect(second.participantId, first.participantId);
      expect(second.weekKey, first.weekKey);

      final List<Map<String, Object?>> history = await repository.getHistory(
        'uid-1',
      );
      expect(history.single['score'], 300);
      expect(await database.pendingScores.countWaiting(), 1);
    });

    test('two attempts saved at the same time keep one', () async {
      final List<SavedMatchResult> saved = await Future.wait([
        attempt(300),
        attempt(900),
      ]);

      expect(saved.where((SavedMatchResult s) => s.isRepeat), hasLength(1));
      expect(await repository.getHistory('uid-1'), hasLength(1));
    });

    test('another player on this phone has their own first attempt', () async {
      await attempt(300);
      final SavedMatchResult other = await attempt(
        900,
        playerId: 'uid-2',
        displayName: 'Omar',
      );

      expect(other.isRepeat, isFalse);
      expect((await repository.getHistory('uid-2')).single['score'], 900);
    });

    test('another challenge counts separately', () async {
      await attempt(300);

      expect(
        (await attempt(900, challengeId: 'challenge-2')).isRepeat,
        isFalse,
      );
      expect(await repository.getHistory('uid-1'), hasLength(2));
    });
  });
}
