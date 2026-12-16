import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/errors/game_state_exception.dart';
import 'package:quizrena/core/game/game_engine.dart';
import 'package:quizrena/core/game/game_state.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';

Question _makeQuestion(int index, {String type = 'multiple', int seed = 42}) {
  if (type == 'boolean') {
    return Question.fromJson(<String, dynamic>{
      'category': 'Science',
      'type': 'boolean',
      'difficulty': 'easy',
      'question': 'True/False question #$index?',
      'correct_answer': 'True',
      'incorrect_answers': <String>['False'],
    }, random: Random(seed + index));
  }

  return Question.fromJson(<String, dynamic>{
    'category': 'General Knowledge',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Sample question #$index?',
    'correct_answer': 'Correct $index',
    'incorrect_answers': <String>[
      'Wrong ${index}A',
      'Wrong ${index}B',
      'Wrong ${index}C',
    ],
  }, random: Random(seed + index));
}

void main() {
  group('GameEngine - state machine transitions', () {
    test('starts in setup and transitions setup -> playing -> finished', () {
      final GameEngine engine = GameEngine(random: Random(1));
      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];

      expect(engine.state, GameState.setup);
      expect(engine.currentQuestion, isNull);
      expect(engine.visibleOptions, isEmpty);

      engine.start(questions: questions, secondsPerQuestion: 15);
      expect(engine.state, GameState.playing);
      expect(engine.currentIndex, 0);
      expect(engine.currentQuestion, questions[0]);

      engine.submitAnswer(questions[0].correctAnswer, remainingSeconds: 15);
      expect(engine.state, GameState.playing);
      expect(engine.currentIndex, 1);

      engine.submitAnswer(questions[1].correctAnswer, remainingSeconds: 12);
      expect(engine.state, GameState.finished);
      expect(engine.currentQuestion, isNull);
      expect(engine.visibleOptions, isEmpty);
    });

    test('allows explicit playing -> finished via endGame()', () {
      final GameEngine engine = GameEngine(random: Random(1));
      engine.start(questions: <Question>[_makeQuestion(1), _makeQuestion(2)]);

      engine.endGame();
      expect(engine.state, GameState.finished);
      expect(engine.currentQuestion, isNull);
    });

    test('rejects starting with empty questions or non-positive timer', () {
      final GameEngine engine = GameEngine();

      expect(
        () => engine.start(questions: const <Question>[]),
        throwsArgumentError,
      );
      expect(engine.state, GameState.setup);

      expect(
        () => engine.start(
          questions: <Question>[_makeQuestion(1)],
          secondsPerQuestion: 0,
        ),
        throwsArgumentError,
      );
      expect(engine.state, GameState.setup);
    });

    test('rejects setup -> finished without mutating state', () {
      final GameEngine engine = GameEngine();

      expect(() => engine.endGame(), throwsA(isA<GameStateException>()));
      expect(
        () => engine.transitionTo(GameState.finished),
        throwsA(isA<GameStateException>()),
      );
      expect(engine.state, GameState.setup);
    });

    test('rejects playing -> setup and playing -> playing', () {
      final GameEngine engine = GameEngine();
      final Question q1 = _makeQuestion(1);
      engine.start(questions: <Question>[q1]);

      expect(
        () => engine.transitionTo(GameState.setup),
        throwsA(isA<GameStateException>()),
      );
      expect(
        () => engine.start(questions: <Question>[_makeQuestion(2)]),
        throwsA(isA<GameStateException>()),
      );
      expect(engine.state, GameState.playing);
      expect(engine.currentQuestion, q1);
    });

    test('rejects finished -> playing and finished -> setup', () {
      final GameEngine engine = GameEngine();
      final Question q1 = _makeQuestion(1);
      engine.start(questions: <Question>[q1]);
      engine.submitAnswer(q1.correctAnswer, remainingSeconds: 10);
      expect(engine.state, GameState.finished);

      expect(
        () => engine.start(questions: <Question>[_makeQuestion(2)]),
        throwsA(isA<GameStateException>()),
      );
      expect(
        () => engine.transitionTo(GameState.playing),
        throwsA(isA<GameStateException>()),
      );
      expect(
        () => engine.transitionTo(GameState.setup),
        throwsA(isA<GameStateException>()),
      );
      expect(() => engine.endGame(), throwsA(isA<GameStateException>()));
      expect(engine.state, GameState.finished);
      expect(engine.answerRecords.length, 1);
    });

    test('rejects gameplay actions while in setup or finished', () {
      final GameEngine engine = GameEngine();
      final Question q1 = _makeQuestion(1);

      // In setup
      expect(
        () => engine.submitAnswer(q1.correctAnswer, remainingSeconds: 10),
        throwsA(isA<GameStateException>()),
      );
      expect(() => engine.handleTimeout(), throwsA(isA<GameStateException>()));
      expect(() => engine.useFiftyFifty(), throwsA(isA<GameStateException>()));
      expect(() => engine.skipQuestion(), throwsA(isA<GameStateException>()));
      expect(engine.state, GameState.setup);

      // Transition to finished
      engine.start(questions: <Question>[q1]);
      engine.submitAnswer(q1.correctAnswer, remainingSeconds: 10);
      final int scoreAtFinish = engine.score;

      expect(
        () => engine.submitAnswer(q1.correctAnswer, remainingSeconds: 10),
        throwsA(isA<GameStateException>()),
      );
      expect(() => engine.handleTimeout(), throwsA(isA<GameStateException>()));
      expect(() => engine.useFiftyFifty(), throwsA(isA<GameStateException>()));
      expect(() => engine.skipQuestion(), throwsA(isA<GameStateException>()));
      expect(engine.score, scoreAtFinish);
      expect(engine.answerRecords.length, 1);
    });

    test(
      'GameState.canTransitionTo enforces strict one-way lifecycle matrix',
      () {
        expect(GameState.setup.canTransitionTo(GameState.setup), isFalse);
        expect(GameState.setup.canTransitionTo(GameState.playing), isTrue);
        expect(GameState.setup.canTransitionTo(GameState.finished), isFalse);

        expect(GameState.playing.canTransitionTo(GameState.setup), isFalse);
        expect(GameState.playing.canTransitionTo(GameState.playing), isFalse);
        expect(GameState.playing.canTransitionTo(GameState.finished), isTrue);

        expect(GameState.finished.canTransitionTo(GameState.setup), isFalse);
        expect(GameState.finished.canTransitionTo(GameState.playing), isFalse);
        expect(GameState.finished.canTransitionTo(GameState.finished), isFalse);
      },
    );

    test(
      'transitionTo rejects setup -> playing and allows playing -> finished',
      () {
        final GameEngine engine = GameEngine(random: Random(2));

        expect(
          () => engine.transitionTo(GameState.playing),
          throwsA(isA<GameStateException>()),
        );
        expect(engine.state, GameState.setup);

        engine.start(questions: <Question>[_makeQuestion(1), _makeQuestion(2)]);
        engine.transitionTo(GameState.finished);
        expect(engine.state, GameState.finished);
        expect(engine.currentQuestion, isNull);
      },
    );

    test('rejects invalid playerCount and unknown chosenOption without mutating state', () {
      final GameEngine engine = GameEngine(random: Random(3));

      expect(
        () => engine.start(
          questions: <Question>[_makeQuestion(1)],
          playerCount: 0,
        ),
        throwsArgumentError,
      );
      expect(engine.state, GameState.setup);

      final Question q1 = _makeQuestion(1);
      engine.start(questions: <Question>[q1, _makeQuestion(2)]);

      expect(
        () => engine.submitAnswer('Not An Option', remainingSeconds: 10),
        throwsArgumentError,
      );
      expect(engine.state, GameState.playing);
      expect(engine.currentIndex, 0);
      expect(engine.score, 0);
      expect(engine.answerRecords, isEmpty);
    });
  });

  group('GameEngine - lifelines', () {
    test('50/50 always leaves correct answer + 1 wrong option over 150 random runs and blocks reuse', () {
      for (int seed = 0; seed < 150; seed++) {
        final GameEngine engine = GameEngine(random: Random(seed));
        final Question q1 = _makeQuestion(1, seed: seed);
        final Question q2 = _makeQuestion(2, seed: seed);
        engine.start(questions: <Question>[q1, q2]);

        expect(engine.isFiftyFiftyAvailable, isTrue);
        expect(engine.hasUsedFiftyFifty, isFalse);
        expect(engine.visibleOptions, orderedEquals(q1.options));

        final List<String> remaining = engine.useFiftyFifty();
        expect(engine.isFiftyFiftyAvailable, isFalse);
        expect(engine.hasUsedFiftyFifty, isTrue);
        expect(remaining.length, 2);
        expect(remaining, contains(q1.correctAnswer));
        expect(remaining.where((String o) => o != q1.correctAnswer).length, 1);
        expect(engine.eliminatedOptions.length, 2);
        expect(engine.eliminatedOptions, isNot(contains(q1.correctAnswer)));
        expect(
          engine.eliminatedOptions.every(q1.incorrectAnswers.contains),
          isTrue,
        );

        // Preserves original pre-shuffled relative order.
        final List<String> expectedOrder = q1.options
            .where((String o) => remaining.contains(o))
            .toList();
        expect(remaining, orderedEquals(expectedOrder));

        // Submitting an eliminated option is rejected without mutating state.
        final String removed = engine.eliminatedOptions.first;
        expect(
          () => engine.submitAnswer(removed, remainingSeconds: 10),
          throwsA(isA<GameStateException>()),
        );
        expect(engine.currentIndex, 0);

        // Second 50/50 use in the same game is rejected.
        expect(
          () => engine.useFiftyFifty(),
          throwsA(isA<GameStateException>()),
        );

        // Answer record captures usedFiftyFifty on Q1, then resets for Q2.
        final MatchAnswerRecord firstRecord = engine.submitAnswer(
          q1.correctAnswer,
          remainingSeconds: 10,
        );
        expect(firstRecord.usedFiftyFifty, isTrue);
        expect(firstRecord.usedAnyLifeline, isTrue);

        expect(engine.currentIndex, 1);
        expect(engine.visibleOptions, orderedEquals(q2.options));
        expect(engine.isFiftyFiftyAvailable, isFalse);
        expect(
          () => engine.useFiftyFifty(),
          throwsA(isA<GameStateException>()),
        );

        final MatchAnswerRecord secondRecord = engine.submitAnswer(
          q2.correctAnswer,
          remainingSeconds: 10,
        );
        expect(secondRecord.usedFiftyFifty, isFalse);
        expect(secondRecord.usedAnyLifeline, isFalse);
      }
    });

    test('per-player lifelines isolate 50/50 and Skip between players and map to DB flags', () {
      final GameEngine engine = GameEngine(random: Random(9));
      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
        _makeQuestion(3),
        _makeQuestion(4),
      ];
      engine.start(questions: questions, playerCount: 2);

      expect(engine.playerCount, 2);
      expect(engine.activePlayerIndex, 0);
      expect(engine.isFiftyFiftyAvailableFor(0), isTrue);
      expect(engine.isFiftyFiftyAvailableFor(1), isTrue);
      expect(engine.isSkipAvailableFor(0), isTrue);
      expect(engine.isSkipAvailableFor(1), isTrue);

      // Player 0 uses both 50/50 and Skip.
      engine.useFiftyFifty();
      final MatchAnswerRecord p0Skip = engine.skipQuestion(
        remainingSeconds: 12,
      );
      expect(p0Skip.usedFiftyFifty, isTrue);
      expect(p0Skip.wasSkipped, isTrue);
      expect(engine.isFiftyFiftyAvailableFor(0), isFalse);
      expect(engine.isSkipAvailableFor(0), isFalse);
      expect(engine.participantLifelinesDbMap(0), <String, Object?>{
        'used_fifty_fifty': 1,
        'used_skip': 1,
      });

      // Switch to Player 1: both lifelines remain available.
      engine.setActivePlayer(1);
      expect(engine.isFiftyFiftyAvailable, isTrue);
      expect(engine.isSkipAvailable, isTrue);
      expect(engine.participantLifelinesDbMap(1), <String, Object?>{
        'used_fifty_fifty': 0,
        'used_skip': 0,
      });

      engine.useFiftyFifty();
      expect(engine.isFiftyFiftyAvailableFor(1), isFalse);
      expect(engine.isSkipAvailableFor(1), isTrue);
      expect(engine.participantLifelinesDbMap(1), <String, Object?>{
        'used_fifty_fifty': 1,
        'used_skip': 0,
      });
    });

    test('50/50 rejects boolean question without consuming lifeline', () {
      final GameEngine engine = GameEngine(random: Random(1));
      final Question boolQ = _makeQuestion(1, type: 'boolean');
      engine.start(questions: <Question>[boolQ]);

      expect(() => engine.useFiftyFifty(), throwsA(isA<GameStateException>()));
      expect(engine.isFiftyFiftyAvailable, isTrue);
      expect(engine.visibleOptions.length, 2);
    });

    test('Skip advances question, records skipped, awards 0, resets streak, blocks reuse', () {
      final GameEngine engine = GameEngine(random: Random(1));
      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
        _makeQuestion(3),
      ];
      engine.start(questions: questions, secondsPerQuestion: 15);

      // Build a streak of 1 first.
      engine.submitAnswer(questions[0].correctAnswer, remainingSeconds: 15);
      expect(engine.currentStreak, 1);
      expect(engine.maxStreak, 1);
      expect(engine.score, 150);

      // Skip Q2 after 5 seconds.
      final MatchAnswerRecord skipped = engine.skipQuestion(
        remainingSeconds: 10,
      );
      expect(engine.isSkipAvailable, isFalse);
      expect(engine.currentIndex, 2);
      expect(engine.currentStreak, 0);
      expect(engine.maxStreak, 1);
      expect(engine.score, 150);
      expect(skipped.questionId, questions[1].id);
      expect(skipped.questionNumber, 2);
      expect(skipped.chosenAnswer, isNull);
      expect(skipped.isCorrect, isFalse);
      expect(skipped.wasSkipped, isTrue);
      expect(skipped.wasTimedOut, isFalse);
      expect(skipped.timeTakenSeconds, 5);
      expect(skipped.pointsEarned, 0);

      // Disallow second skip.
      expect(
        () => engine.skipQuestion(remainingSeconds: 12),
        throwsA(isA<GameStateException>()),
      );
      expect(engine.currentIndex, 2);
    });

    test('Skip on the last question transitions to finished', () {
      final GameEngine engine = GameEngine(random: Random(1));
      final Question q1 = _makeQuestion(1);
      engine.start(questions: <Question>[q1], secondsPerQuestion: 15);

      final MatchAnswerRecord record = engine.skipQuestion(
        remainingSeconds: 12,
      );
      expect(engine.state, GameState.finished);
      expect(record.wasSkipped, isTrue);
      expect(record.chosenAnswer, isNull);
      expect(record.timeTakenSeconds, 3);
    });
  });

  group('GameEngine - timeout & MatchAnswerRecord DB mapping', () {
    test('timeout resets streak, records full elapsed time, awards 0', () {
      final GameEngine engine = GameEngine(random: Random(1));
      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];
      engine.start(questions: questions, secondsPerQuestion: 15);

      engine.submitAnswer(questions[0].correctAnswer, remainingSeconds: 15);
      expect(engine.currentStreak, 1);

      final MatchAnswerRecord timedOut = engine.handleTimeout();
      expect(engine.state, GameState.finished);
      expect(engine.currentStreak, 0);
      expect(engine.maxStreak, 1);
      expect(timedOut.chosenAnswer, isNull);
      expect(timedOut.isCorrect, isFalse);
      expect(timedOut.wasSkipped, isFalse);
      expect(timedOut.wasTimedOut, isTrue);
      expect(timedOut.timeTakenSeconds, 15);
      expect(timedOut.timeTakenMs, 15000);
      expect(timedOut.pointsEarned, 0);

      final Map<String, dynamic> cachedRow = timedOut.toDbMap(
        id: 'ans-2',
        participantId: 'part-1',
      );
      expect(cachedRow['id'], 'ans-2');
      expect(cachedRow['participant_id'], 'part-1');
      expect(cachedRow['question_number'], 2);
      expect(cachedRow['cached_question_id'], questions[1].id);
      expect(cachedRow['pack_question_id'], isNull);
      expect(cachedRow['chosen_answer'], isNull);
      expect(cachedRow['is_correct'], 0);
      expect(cachedRow['time_taken_ms'], 15000);

      final Map<String, dynamic> packRow = timedOut.toDbMap(
        id: 'ans-2p',
        participantId: 'part-1',
        isPackQuestion: true,
      );
      expect(packRow['cached_question_id'], isNull);
      expect(packRow['pack_question_id'], questions[1].id);
    });

    test('50/50 followed by remaining wrong answer or timeout preserves usedFiftyFifty and clears eliminated options', () {
      // Case A: Choose the remaining wrong option after 50/50
      final GameEngine wrongEngine = GameEngine(random: Random(11));
      final Question q1 = _makeQuestion(1);
      final Question q2 = _makeQuestion(2);
      wrongEngine.start(questions: <Question>[q1, q2], secondsPerQuestion: 15);

      final List<String> remaining = wrongEngine.useFiftyFifty();
      final String survivingWrong = remaining.firstWhere(
        (String o) => o != q1.correctAnswer,
      );
      final MatchAnswerRecord wrongRecord = wrongEngine.submitAnswer(
        survivingWrong,
        remainingSeconds: 10,
      );
      expect(wrongRecord.isCorrect, isFalse);
      expect(wrongRecord.usedFiftyFifty, isTrue);
      expect(wrongRecord.pointsEarned, 0);
      expect(wrongEngine.currentStreak, 0);
      expect(wrongEngine.eliminatedOptions, isEmpty);
      expect(wrongEngine.visibleOptions, orderedEquals(q2.options));

      // Case B: Timeout after 50/50 on the last question
      final GameEngine timeoutEngine = GameEngine(random: Random(12));
      timeoutEngine.start(questions: <Question>[q1], secondsPerQuestion: 15);
      timeoutEngine.useFiftyFifty();
      final MatchAnswerRecord timeoutRecord = timeoutEngine.handleTimeout();
      expect(timeoutEngine.state, GameState.finished);
      expect(timeoutRecord.wasTimedOut, isTrue);
      expect(timeoutRecord.usedFiftyFifty, isTrue);
      expect(timeoutEngine.eliminatedOptions, isEmpty);
    });
  });

  group('GameEngine - pass-and-play turn order & per-player tracking', () {
    test('rotates turns round-robin across 3 players on answers, skips, and timeouts', () {
      final GameEngine engine = GameEngine(random: Random(20));
      final List<Question> questions = <Question>[
        for (int i = 1; i <= 6; i++) _makeQuestion(i),
      ];
      engine.start(
        questions: questions,
        secondsPerQuestion: 15,
        playerNames: <String>['Alice', 'Bob', 'Cara'],
      );

      expect(engine.playerCount, 3);
      expect(engine.playerNames, <String>['Alice', 'Bob', 'Cara']);
      expect(engine.activePlayerIndex, 0);
      expect(engine.activePlayerName, 'Alice');

      // Q1 (Alice): correct -> 150 pts, streak 1; turn advances to Bob
      engine.submitAnswer(questions[0].correctAnswer, remainingSeconds: 15);
      expect(engine.activePlayerIndex, 1);
      expect(engine.activePlayerName, 'Bob');

      // Q2 (Bob): skips -> 0 pts, streak 0; turn advances to Cara
      engine.skipQuestion(remainingSeconds: 12);
      expect(engine.activePlayerIndex, 2);
      expect(engine.activePlayerName, 'Cara');

      // Q3 (Cara): timeout -> 0 pts, streak 0; turn wraps back to Alice
      engine.handleTimeout();
      expect(engine.activePlayerIndex, 0);
      expect(engine.activePlayerName, 'Alice');

      // Q4 (Alice): 2nd consecutive correct -> 100 + 50 + 20 = 170 pts (streak preserved!)
      engine.submitAnswer(questions[3].correctAnswer, remainingSeconds: 15);
      expect(engine.scoreFor(0), 320);
      expect(engine.currentStreakFor(0), 2);
      expect(engine.maxStreakFor(0), 2);
      expect(engine.correctCountFor(0), 2);
      expect(engine.activePlayerIndex, 1);

      // Q5 (Bob): correct -> 100 + 40 + 0 = 140 pts; turn advances to Cara
      engine.submitAnswer(questions[4].correctAnswer, remainingSeconds: 12);
      expect(engine.scoreFor(1), 140);
      expect(engine.currentStreakFor(1), 1);
      expect(engine.activePlayerIndex, 2);

      // Q6 (Cara): wrong -> 0 pts; session finishes
      engine.submitAnswer(
        questions[5].incorrectAnswers.first,
        remainingSeconds: 8,
      );
      expect(engine.state, GameState.finished);
      expect(engine.scoreFor(2), 0);
      expect(engine.correctCountFor(2), 0);

      // Standings ranked descending by score
      expect(engine.playerStandings, <({String name, int score})>[
        (name: 'Alice', score: 320),
        (name: 'Bob', score: 140),
        (name: 'Cara', score: 0),
      ]);
    });

    test('preserves seat order on score ties in 4-player pass-and-play', () {
      final GameEngine engine = GameEngine(random: Random(21));
      final List<Question> questions = <Question>[
        for (int i = 1; i <= 4; i++) _makeQuestion(i),
      ];
      engine.start(
        questions: questions,
        secondsPerQuestion: 15,
        playerNames: <String>['P1', 'P2', 'P3', 'P4'],
      );

      // P1 and P3 both earn 150; P2 earns 100; P4 earns 0.
      engine.submitAnswer(questions[0].correctAnswer, remainingSeconds: 15);
      engine.submitAnswer(questions[1].correctAnswer, remainingSeconds: 0);
      engine.submitAnswer(questions[2].correctAnswer, remainingSeconds: 15);
      engine.submitAnswer(
        questions[3].incorrectAnswers.first,
        remainingSeconds: 10,
      );

      expect(engine.state, GameState.finished);
      expect(engine.playerStandings, <({String name, int score})>[
        (name: 'P1', score: 150),
        (name: 'P3', score: 150),
        (name: 'P2', score: 100),
        (name: 'P4', score: 0),
      ]);
    });

    test('validates playerNames uniqueness, non-blank entries, and playerCount consistency', () {
      final GameEngine engine = GameEngine(random: Random(22));
      final List<Question> qs = <Question>[_makeQuestion(1)];

      expect(
        () => engine.start(questions: qs, playerNames: const <String>[]),
        throwsArgumentError,
      );
      expect(
        () => engine.start(questions: qs, playerNames: <String>['Alice', '  ']),
        throwsArgumentError,
      );
      expect(
        () => engine.start(
          questions: qs,
          playerNames: <String>['Alice', 'alice'],
        ),
        throwsArgumentError,
      );
      expect(
        () => engine.start(
          questions: qs,
          playerCount: 3,
          playerNames: <String>['Alice', 'Bob'],
        ),
        throwsArgumentError,
      );
      expect(engine.state, GameState.setup);
    });
  });
}
