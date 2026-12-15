import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/errors/game_state_exception.dart';
import 'package:quizrena/core/game/game_state.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';

Question _makeQuestion(int index) {
  return Question.fromJson(<String, dynamic>{
    'category': 'Science & Nature',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Question #$index?',
    'correct_answer': 'Answer $index',
    'incorrect_answers': <String>[
      'Distractor ${index}A',
      'Distractor ${index}B',
      'Distractor ${index}C',
    ],
  }, random: Random(100 + index));
}

class _FakeClock {
  _FakeClock([DateTime? initial])
    : _now = initial ?? DateTime.utc(2026, 12, 4, 12);

  DateTime _now;

  DateTime call() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
}

class _FakeTimer implements Timer {
  _FakeTimer(this.callback);

  final void Function(Timer timer) callback;
  bool _active = true;
  int _ticks = 0;

  @override
  bool get isActive => _active;

  @override
  int get tick => _ticks;

  void fire() {
    if (!_active) {
      return;
    }
    _ticks++;
    callback(this);
  }

  @override
  void cancel() {
    _active = false;
  }
}

void main() {
  group('GameViewModel - full multi-question session & answerRecords', () {
    test('tracks score, streaks, lifelines, time, and records accurately', () {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(7),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      int notifications = 0;
      vm.addListener(() => notifications++);

      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
        _makeQuestion(3),
        _makeQuestion(4),
        _makeQuestion(5),
      ];

      expect(vm.state, GameState.setup);
      expect(vm.currentQuestion, isNull);
      expect(vm.remainingSeconds, 0);
      expect(vm.score, 0);
      expect(vm.answerRecords, isEmpty);
      expect(vm.isPaused, isFalse);
      expect(vm.selectedOption, isNull);

      vm.startGame(questions: questions, secondsPerQuestion: 15);
      expect(vm.state, GameState.playing);
      expect(vm.currentIndex, 0);
      expect(vm.currentQuestion, questions[0]);
      expect(vm.remainingSeconds, 15);
      expect(vm.visibleOptions, orderedEquals(questions[0].options));
      expect(notifications, 1);

      // Q1: Instant correct answer (0s elapsed -> 100 + 50 + 0 = 150).
      vm.submitAnswer(questions[0].correctAnswer);
      expect(vm.score, 150);
      expect(vm.currentStreak, 1);
      expect(vm.maxStreak, 1);
      expect(vm.currentIndex, 1);
      expect(vm.remainingSeconds, 15);

      // Q2: Use 50/50, advance 3s (12s left), answer correctly (100 + 40 + 20 = 160).
      vm.useFiftyFifty();
      expect(vm.isFiftyFiftyAvailable, isFalse);
      expect(vm.visibleOptions.length, 2);
      expect(vm.visibleOptions, contains(questions[1].correctAnswer));
      clock.advance(const Duration(seconds: 3));
      vm.tickTimer();
      expect(vm.remainingSeconds, 12);
      vm.submitAnswer(questions[1].correctAnswer);
      expect(vm.score, 310);
      expect(vm.currentStreak, 2);
      expect(vm.maxStreak, 2);
      expect(vm.currentIndex, 2);
      expect(vm.remainingSeconds, 15);
      expect(vm.visibleOptions, orderedEquals(questions[2].options));

      // Q3: Advance 5s (10s left), then Skip -> 0 pts, streak reset to 0.
      clock.advance(const Duration(seconds: 5));
      vm.tickTimer();
      expect(vm.remainingSeconds, 10);
      vm.skipQuestion();
      expect(vm.isSkipAvailable, isFalse);
      expect(vm.score, 310);
      expect(vm.currentStreak, 0);
      expect(vm.maxStreak, 2);
      expect(vm.currentIndex, 3);
      expect(vm.remainingSeconds, 15);

      // Q4: Advance 4s (11s left), answer wrong -> 0 pts, streak stays 0.
      clock.advance(const Duration(seconds: 4));
      vm.tickTimer();
      vm.submitAnswer(questions[3].incorrectAnswers.first);
      expect(vm.score, 310);
      expect(vm.currentStreak, 0);
      expect(vm.currentIndex, 4);
      expect(vm.remainingSeconds, 15);

      // Q5: Let countdown expire (15s elapsed) -> timeout auto-submits & finishes.
      clock.advance(const Duration(seconds: 15));
      vm.tickTimer();
      expect(vm.state, GameState.finished);
      expect(vm.currentQuestion, isNull);
      expect(vm.remainingSeconds, 0);
      expect(vm.score, 310);
      expect(vm.currentStreak, 0);
      expect(vm.maxStreak, 2);
      expect(vm.correctCount, 2);
      expect(vm.accuracy, closeTo(0.4, 1e-9));

      // Verify all 5 answerRecords.
      expect(vm.answerRecords.length, 5);

      // Q1 record
      expect(vm.answerRecords[0].questionId, questions[0].id);
      expect(vm.answerRecords[0].chosenAnswer, questions[0].correctAnswer);
      expect(vm.answerRecords[0].isCorrect, isTrue);
      expect(vm.answerRecords[0].timeTakenSeconds, 0);
      expect(vm.answerRecords[0].pointsEarned, 150);
      expect(vm.answerRecords[0].wasSkipped, isFalse);

      // Q2 record
      expect(vm.answerRecords[1].chosenAnswer, questions[1].correctAnswer);
      expect(vm.answerRecords[1].isCorrect, isTrue);
      expect(vm.answerRecords[1].timeTakenSeconds, 3);
      expect(vm.answerRecords[1].pointsEarned, 160);

      // Q3 record (skipped)
      expect(vm.answerRecords[2].chosenAnswer, isNull);
      expect(vm.answerRecords[2].isCorrect, isFalse);
      expect(vm.answerRecords[2].timeTakenSeconds, 5);
      expect(vm.answerRecords[2].pointsEarned, 0);
      expect(vm.answerRecords[2].wasSkipped, isTrue);

      // Q4 record (wrong)
      expect(
        vm.answerRecords[3].chosenAnswer,
        questions[3].incorrectAnswers.first,
      );
      expect(vm.answerRecords[3].isCorrect, isFalse);
      expect(vm.answerRecords[3].timeTakenSeconds, 4);
      expect(vm.answerRecords[3].pointsEarned, 0);
      expect(vm.answerRecords[3].wasSkipped, isFalse);

      // Q5 record (timeout)
      expect(vm.answerRecords[4].chosenAnswer, isNull);
      expect(vm.answerRecords[4].isCorrect, isFalse);
      expect(vm.answerRecords[4].timeTakenSeconds, 15);
      expect(vm.answerRecords[4].pointsEarned, 0);
      expect(vm.answerRecords[4].wasSkipped, isFalse);
      expect(vm.answerRecords[4].wasTimedOut, isTrue);

      // Total elapsed time: 0 + 3 + 5 + 4 + 15 = 27s.
      expect(vm.totalTimeTaken, 27);
    });
  });

  group('GameViewModel - timestamp countdown, timeout & pause/resume', () {
    test(
      'timeout auto-advances mid-game, resets streak, and finishes on last',
      () {
        final _FakeClock clock = _FakeClock();
        final List<_FakeTimer> createdTimers = <_FakeTimer>[];
        final GameViewModel vm = GameViewModel(
          random: Random(3),
          clock: clock.call,
          timerFactory: (Duration duration, void Function(Timer) callback) {
            expect(duration, GameViewModel.defaultTickInterval);
            final _FakeTimer timer = _FakeTimer(callback);
            createdTimers.add(timer);
            return timer;
          },
        );
        addTearDown(vm.dispose);

        final List<Question> questions = <Question>[
          _makeQuestion(1),
          _makeQuestion(2),
          _makeQuestion(3),
        ];
        vm.startGame(questions: questions, secondsPerQuestion: 15);

        // Answer Q1 correctly to build a streak of 1.
        vm.submitAnswer(questions[0].correctAnswer);
        expect(vm.currentStreak, 1);
        expect(vm.currentIndex, 1);
        expect(createdTimers.length, 2);

        // Select an option on Q2, then let Q2 expire without submitting.
        vm.selectOption(questions[1].correctAnswer);
        expect(vm.selectedOption, questions[1].correctAnswer);

        clock.advance(const Duration(seconds: 15));
        final _FakeTimer q2Timer = createdTimers.last;
        q2Timer.fire();

        // Old ticker cancelled immediately (prevents double-firing).
        expect(q2Timer.isActive, isFalse);
        q2Timer.fire(); // Calling again does nothing.

        expect(vm.state, GameState.playing);
        expect(vm.currentIndex, 2);
        expect(vm.currentStreak, 0);
        expect(vm.maxStreak, 1);
        expect(vm.selectedOption, isNull);
        expect(vm.remainingSeconds, 15);
        expect(createdTimers.length, 3);
        expect(createdTimers.last.isActive, isTrue);

        final MatchAnswerRecord q2Record = vm.answerRecords[1];
        expect(q2Record.chosenAnswer, isNull);
        expect(q2Record.isCorrect, isFalse);
        expect(q2Record.wasTimedOut, isTrue);
        expect(q2Record.wasSkipped, isFalse);
        expect(q2Record.pointsEarned, 0);
        expect(q2Record.timeTakenSeconds, 15);

        // Let final question (Q3) expire -> finishes game and cancels ticker.
        clock.advance(const Duration(seconds: 15));
        createdTimers.last.fire();
        expect(vm.state, GameState.finished);
        expect(vm.remainingSeconds, 0);
        expect(createdTimers.last.isActive, isFalse);
        expect(vm.answerRecords.length, 3);
        expect(vm.answerRecords[2].wasTimedOut, isTrue);
      },
    );

    test('pausing at t=4s, waiting 30s in background, and resuming keeps 11s left and expires after 11s active', () {
      final _FakeClock clock = _FakeClock();
      final List<_FakeTimer> createdTimers = <_FakeTimer>[];
      final GameViewModel vm = GameViewModel(
        random: Random(4),
        clock: clock.call,
        timerFactory: (Duration duration, void Function(Timer) callback) {
          final _FakeTimer timer = _FakeTimer(callback);
          createdTimers.add(timer);
          return timer;
        },
      );
      addTearDown(vm.dispose);

      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];
      vm.startGame(questions: questions, secondsPerQuestion: 15);
      expect(vm.remainingSeconds, 15);
      expect(createdTimers.length, 1);
      expect(createdTimers.first.isActive, isTrue);

      // Advance 4s of active play.
      clock.advance(const Duration(seconds: 4));
      createdTimers.last.fire();
      expect(vm.remainingSeconds, 11);
      expect(vm.elapsedDuration, const Duration(seconds: 4));

      // Pause at t = 4s.
      vm.pauseTimer();
      expect(vm.isPaused, isTrue);
      expect(createdTimers.last.isActive, isFalse);
      expect(vm.remainingSeconds, 11);

      // Wait 30s in the background; timer must NOT advance or time out.
      clock.advance(const Duration(seconds: 30));
      vm.tickTimer();
      expect(vm.state, GameState.playing);
      expect(vm.currentIndex, 0);
      expect(vm.isPaused, isTrue);
      expect(vm.remainingSeconds, 11);
      expect(vm.remainingDuration, const Duration(seconds: 11));

      // Resume: still 11s remaining, new ticker started.
      vm.resumeTimer();
      expect(vm.isPaused, isFalse);
      expect(vm.state, GameState.playing);
      expect(vm.currentIndex, 0);
      expect(vm.remainingSeconds, 11);
      expect(createdTimers.length, 2);
      expect(createdTimers.last.isActive, isTrue);

      // Advance 10s of active play -> 1s remaining, still on Q1.
      clock.advance(const Duration(seconds: 10));
      createdTimers.last.fire();
      expect(vm.currentIndex, 0);
      expect(vm.remainingSeconds, 1);

      // Advance final 1s (total 11s active after resume) -> expires & advances to Q2.
      clock.advance(const Duration(seconds: 1));
      createdTimers.last.fire();
      expect(vm.currentIndex, 1);
      expect(vm.remainingSeconds, 15);
      expect(vm.answerRecords.length, 1);
      expect(vm.answerRecords.first.wasTimedOut, isTrue);
      expect(vm.answerRecords.first.timeTakenSeconds, 15);
    });

    test(
      'preserves sub-second accuracy across multiple pause/resume cycles',
      () {
        final _FakeClock clock = _FakeClock();
        final GameViewModel vm = GameViewModel(
          clock: clock.call,
          enableAutoTimer: false,
        );
        addTearDown(vm.dispose);

        vm.startGame(
          questions: <Question>[_makeQuestion(1), _makeQuestion(2)],
          secondsPerQuestion: 10,
        );

        // Active 2.4s -> pause -> background 20s -> resume.
        clock.advance(const Duration(milliseconds: 2400));
        vm.pauseTimer();
        expect(vm.remainingDuration, const Duration(milliseconds: 7600));
        expect(vm.remainingSeconds, 8);
        expect(vm.remainingProgress, closeTo(0.76, 1e-9));

        clock.advance(const Duration(seconds: 20));
        vm.resumeTimer();
        expect(vm.remainingDuration, const Duration(milliseconds: 7600));

        // Active 7.5s (total 9.9s) -> still 100ms left (1s ceiling).
        clock.advance(const Duration(milliseconds: 7500));
        vm.tickTimer();
        expect(vm.currentIndex, 0);
        expect(vm.remainingDuration, const Duration(milliseconds: 100));
        expect(vm.remainingSeconds, 1);

        // Final 100ms -> hits 0 and times out.
        clock.advance(const Duration(milliseconds: 100));
        vm.tickTimer();
        expect(vm.currentIndex, 1);
        expect(vm.remainingSeconds, 10);
      },
    );

    test('resumeTimer immediately triggers timeout if already expired', () {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      vm.startGame(
        questions: <Question>[_makeQuestion(1)],
        secondsPerQuestion: 5,
      );

      // Clock reaches 5s before pauseTimer captures it.
      clock.advance(const Duration(seconds: 5));
      vm.pauseTimer();
      expect(vm.isPaused, isTrue);
      expect(vm.remainingDuration, Duration.zero);
      expect(vm.state, GameState.playing);

      // Resuming immediately commits timeout and transitions to finished.
      vm.resumeTimer();
      expect(vm.state, GameState.finished);
      expect(vm.isPaused, isFalse);
      expect(vm.answerRecords.single.wasTimedOut, isTrue);
    });

    test(
      'pauseTimer and resumeTimer are idempotent and safe outside playing',
      () {
        final _FakeClock clock = _FakeClock();
        final GameViewModel vm = GameViewModel(
          clock: clock.call,
          enableAutoTimer: false,
        );
        addTearDown(vm.dispose);

        int notifications = 0;
        vm.addListener(() => notifications++);

        // No-op in setup.
        vm.pauseTimer();
        vm.resumeTimer();
        expect(vm.isPaused, isFalse);
        expect(notifications, 0);

        vm.startGame(questions: <Question>[_makeQuestion(1)]);
        notifications = 0;

        // Double pause only notifies once.
        vm.pauseTimer();
        vm.pauseTimer();
        expect(vm.isPaused, isTrue);
        expect(notifications, 1);

        // Double resume only notifies once.
        vm.resumeTimer();
        vm.resumeTimer();
        expect(vm.isPaused, isFalse);
        expect(notifications, 2);
      },
    );
  });

  group('GameViewModel - selection state, reset, and invalid actions', () {
    test(
      'preserves selectedOption until advance and validates against 50/50',
      () {
        final _FakeClock clock = _FakeClock();
        final GameViewModel vm = GameViewModel(
          random: Random(9),
          clock: clock.call,
          enableAutoTimer: false,
        );
        addTearDown(vm.dispose);

        final List<Question> questions = <Question>[
          _makeQuestion(1),
          _makeQuestion(2),
        ];
        vm.startGame(questions: questions, secondsPerQuestion: 15);

        // Select correct option; survives ticks and pause/resume.
        vm.selectOption(questions[0].correctAnswer);
        expect(vm.selectedOption, questions[0].correctAnswer);

        clock.advance(const Duration(seconds: 2));
        vm.tickTimer();
        vm.pauseTimer();
        vm.resumeTimer();
        expect(vm.selectedOption, questions[0].correctAnswer);

        // 50/50 never eliminates the correct answer, so selection survives.
        vm.useFiftyFifty();
        expect(vm.selectedOption, questions[0].correctAnswer);

        // Selecting an eliminated option is rejected.
        final String eliminated = vm.eliminatedOptions.first;
        expect(
          () => vm.selectOption(eliminated),
          throwsA(isA<GameStateException>()),
        );

        // submitSelectedAnswer submits and clears selectedOption for Q2.
        vm.submitSelectedAnswer();
        expect(vm.currentIndex, 1);
        expect(vm.selectedOption, isNull);
        expect(vm.answerRecords.first.isCorrect, isTrue);

        // Calling submitSelectedAnswer with nothing selected throws.
        expect(
          () => vm.submitSelectedAnswer(),
          throwsA(isA<GameStateException>()),
        );

        // clearSelectedOption clears selection cleanly.
        vm.selectOption(questions[1].options.first);
        expect(vm.selectedOption, questions[1].options.first);
        vm.clearSelectedOption();
        expect(vm.selectedOption, isNull);
      },
    );

    test(
      '50/50 clears selectedOption if the highlighted option was eliminated',
      () {
        final GameViewModel vm = GameViewModel(
          random: Random(1),
          enableAutoTimer: false,
        );
        addTearDown(vm.dispose);

        final Question q1 = _makeQuestion(1);
        // Try all 3 wrong answers; at least one will be eliminated by 50/50.
        bool clearedAtLeastOnce = false;
        for (final String wrong in q1.incorrectAnswers) {
          final GameViewModel runVm = GameViewModel(
            random: Random(1),
            enableAutoTimer: false,
          );
          runVm.startGame(questions: <Question>[q1]);
          runVm.selectOption(wrong);
          runVm.useFiftyFifty();
          if (runVm.eliminatedOptions.contains(wrong)) {
            expect(runVm.selectedOption, isNull);
            clearedAtLeastOnce = true;
          } else {
            expect(runVm.selectedOption, wrong);
          }
          runVm.dispose();
        }
        expect(clearedAtLeastOnce, isTrue);
        vm.reset();
      },
    );

    test(
      'reset cancels timers, clears selection/pause, and allows a new match',
      () {
        final _FakeClock clock = _FakeClock();
        final List<_FakeTimer> createdTimers = <_FakeTimer>[];
        final GameViewModel vm = GameViewModel(
          random: Random(2),
          clock: clock.call,
          timerFactory: (Duration duration, void Function(Timer) callback) {
            final _FakeTimer timer = _FakeTimer(callback);
            createdTimers.add(timer);
            return timer;
          },
        );
        addTearDown(vm.dispose);

        final Question q1 = _makeQuestion(1);
        vm.startGame(questions: <Question>[q1], secondsPerQuestion: 5);
        vm.selectOption(q1.correctAnswer);
        expect(createdTimers.single.isActive, isTrue);

        vm.reset();
        expect(createdTimers.single.isActive, isFalse);
        expect(vm.state, GameState.setup);
        expect(vm.score, 0);
        expect(vm.currentStreak, 0);
        expect(vm.maxStreak, 0);
        expect(vm.answerRecords, isEmpty);
        expect(vm.isFiftyFiftyAvailable, isTrue);
        expect(vm.isSkipAvailable, isTrue);
        expect(vm.isPaused, isFalse);
        expect(vm.selectedOption, isNull);
        expect(vm.remainingSeconds, 0);

        vm.startGame(
          questions: <Question>[_makeQuestion(2)],
          secondsPerQuestion: 8,
        );
        expect(vm.state, GameState.playing);
        expect(vm.remainingSeconds, 8);
        expect(createdTimers.length, 2);
        expect(createdTimers.last.isActive, isTrue);
      },
    );

    test('rejects invalid operations without mutating ViewModel state', () {
      final GameViewModel vm = GameViewModel(enableAutoTimer: false);
      addTearDown(vm.dispose);

      expect(
        () => vm.submitAnswer('Anything'),
        throwsA(isA<GameStateException>()),
      );
      expect(
        () => vm.selectOption('Anything'),
        throwsA(isA<GameStateException>()),
      );
      expect(() => vm.useFiftyFifty(), throwsA(isA<GameStateException>()));
      expect(() => vm.skipQuestion(), throwsA(isA<GameStateException>()));
      expect(() => vm.endGame(), throwsA(isA<GameStateException>()));
      expect(vm.state, GameState.setup);

      // tickTimer when not playing is a safe no-op.
      vm.tickTimer();
      expect(vm.state, GameState.setup);
      expect(vm.remainingSeconds, 0);
      expect(vm.remainingProgress, 0.0);
      expect(vm.accuracy, 0.0);
    });

    test('endGame cancels active timer, clears selection, and keeps recorded score', () {
      final _FakeClock clock = _FakeClock();
      final List<_FakeTimer> createdTimers = <_FakeTimer>[];
      final GameViewModel vm = GameViewModel(
        random: Random(8),
        clock: clock.call,
        timerFactory: (Duration duration, void Function(Timer) callback) {
          final _FakeTimer timer = _FakeTimer(callback);
          createdTimers.add(timer);
          return timer;
        },
      );
      addTearDown(vm.dispose);

      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];
      vm.startGame(questions: questions, secondsPerQuestion: 15);
      vm.submitAnswer(questions[0].correctAnswer);
      vm.selectOption(questions[1].options.first);
      expect(createdTimers.last.isActive, isTrue);

      vm.endGame();
      expect(vm.state, GameState.finished);
      expect(createdTimers.last.isActive, isFalse);
      expect(vm.selectedOption, isNull);
      expect(vm.remainingSeconds, 0);
      expect(vm.score, 150);
      expect(vm.answerRecords.length, 1);
    });
  });

  group('GameViewModel - pass-and-play turn order & notifications', () {
    test(
      'advances activePlayerName and resets countdown between player turns',
      () {
        final _FakeClock clock = _FakeClock();
        final GameViewModel vm = GameViewModel(
          random: Random(15),
          clock: clock.call,
          enableAutoTimer: false,
        );
        addTearDown(vm.dispose);

        final List<Question> questions = <Question>[
          _makeQuestion(1),
          _makeQuestion(2),
          _makeQuestion(3),
          _makeQuestion(4),
        ];
        vm.startGame(
          questions: questions,
          secondsPerQuestion: 15,
          playerNames: <String>['Mina', 'Sara'],
        );

        expect(vm.playerCount, 2);
        expect(vm.playerNames, <String>['Mina', 'Sara']);
        expect(vm.activePlayerIndex, 0);
        expect(vm.activePlayerName, 'Mina');

        // Mina answers Q1 after 3s (12s left -> 100 + 40 = 140)
        clock.advance(const Duration(seconds: 3));
        vm.submitAnswer(questions[0].correctAnswer);
        expect(vm.activePlayerIndex, 1);
        expect(vm.activePlayerName, 'Sara');
        expect(vm.remainingSeconds, 15);
        expect(vm.scoreFor(0), 140);
        expect(vm.scoreFor(1), 0);

        // Sara uses 50/50 and answers Q2 at 0s elapsed (-> 150)
        vm.useFiftyFifty();
        expect(vm.isFiftyFiftyAvailableFor(1), isFalse);
        expect(vm.isFiftyFiftyAvailableFor(0), isTrue);
        vm.submitAnswer(questions[1].correctAnswer);
        expect(vm.activePlayerIndex, 0);
        expect(vm.activePlayerName, 'Mina');
        expect(vm.isFiftyFiftyAvailable, isTrue);

        // Mina answers Q3 correctly (streak 2 -> +20 bonus = 170, total 310)
        vm.submitAnswer(questions[2].correctAnswer);
        expect(vm.scoreFor(0), 310);
        expect(vm.currentStreakFor(0), 2);
        expect(vm.maxStreakFor(0), 2);
        expect(vm.correctCountFor(0), 2);

        // Sara times out on Q4 -> game finishes
        clock.advance(const Duration(seconds: 15));
        vm.tickTimer();
        expect(vm.state, GameState.finished);
        expect(vm.playerStandings, <({String name, int score})>[
          (name: 'Mina', score: 310),
          (name: 'Sara', score: 150),
        ]);
      },
    );

    test('setActivePlayer updates active seat and notifies listeners', () {
      final GameViewModel vm = GameViewModel(enableAutoTimer: false);
      addTearDown(vm.dispose);

      vm.startGame(
        questions: <Question>[_makeQuestion(1), _makeQuestion(2)],
        playerNames: <String>['P1', 'P2'],
      );

      int notifications = 0;
      vm.addListener(() => notifications++);

      vm.setActivePlayer(1);
      expect(vm.activePlayerIndex, 1);
      expect(vm.activePlayerName, 'P2');
      expect(notifications, 1);
    });
  });
}
