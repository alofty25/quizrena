import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/errors/game_state_exception.dart';
import 'package:quizrena/core/game/game_state.dart';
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
      final GameViewModel vm = GameViewModel(
        random: Random(7),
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

      // Q2: Use 50/50, wait 3 ticks (12s left), answer correctly (100 + 40 + 20 = 160).
      vm.useFiftyFifty();
      expect(vm.isFiftyFiftyAvailable, isFalse);
      expect(vm.visibleOptions.length, 2);
      expect(vm.visibleOptions, contains(questions[1].correctAnswer));
      for (int i = 0; i < 3; i++) {
        vm.tickTimer();
      }
      expect(vm.remainingSeconds, 12);
      vm.submitAnswer(questions[1].correctAnswer);
      expect(vm.score, 310);
      expect(vm.currentStreak, 2);
      expect(vm.maxStreak, 2);
      expect(vm.currentIndex, 2);
      expect(vm.remainingSeconds, 15);
      expect(vm.visibleOptions, orderedEquals(questions[2].options));

      // Q3: Wait 5 ticks (10s left), then Skip -> 0 pts, streak reset to 0.
      for (int i = 0; i < 5; i++) {
        vm.tickTimer();
      }
      expect(vm.remainingSeconds, 10);
      vm.skipQuestion();
      expect(vm.isSkipAvailable, isFalse);
      expect(vm.score, 310);
      expect(vm.currentStreak, 0);
      expect(vm.maxStreak, 2);
      expect(vm.currentIndex, 3);
      expect(vm.remainingSeconds, 15);

      // Q4: Wait 4 ticks (11s left), answer wrong -> 0 pts, streak stays 0.
      for (int i = 0; i < 4; i++) {
        vm.tickTimer();
      }
      vm.submitAnswer(questions[3].incorrectAnswers.first);
      expect(vm.score, 310);
      expect(vm.currentStreak, 0);
      expect(vm.currentIndex, 4);
      expect(vm.remainingSeconds, 15);

      // Q5: Let countdown expire (15 ticks) -> timeout auto-submits & finishes.
      for (int i = 0; i < 15; i++) {
        vm.tickTimer();
      }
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

  group('GameViewModel - timer lifecycle, reset, and invalid actions', () {
    test('manages injectable periodic timer and cancels on finish/reset', () {
      final List<_FakeTimer> createdTimers = <_FakeTimer>[];
      final GameViewModel vm = GameViewModel(
        random: Random(2),
        timerFactory: (Duration duration, void Function(Timer) callback) {
          expect(duration, const Duration(seconds: 1));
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
      vm.startGame(questions: questions, secondsPerQuestion: 3);

      expect(createdTimers.length, 1);
      expect(createdTimers.first.isActive, isTrue);
      expect(vm.remainingSeconds, 3);

      // Tick 3 times via timer to trigger timeout on Q1 -> advances to Q2.
      createdTimers.last.fire();
      expect(vm.remainingSeconds, 2);
      createdTimers.last.fire();
      expect(vm.remainingSeconds, 1);
      createdTimers.last.fire();

      expect(vm.currentIndex, 1);
      expect(vm.remainingSeconds, 3);
      expect(createdTimers.first.isActive, isFalse);
      expect(createdTimers.length, 2);
      expect(createdTimers.last.isActive, isTrue);

      // Answer Q2 -> finishes game and cancels active timer.
      vm.submitAnswer(questions[1].correctAnswer);
      expect(vm.state, GameState.finished);
      expect(createdTimers.last.isActive, isFalse);

      // Reset returns cleanly to setup and allows a new match.
      vm.reset();
      expect(vm.state, GameState.setup);
      expect(vm.score, 0);
      expect(vm.currentStreak, 0);
      expect(vm.maxStreak, 0);
      expect(vm.answerRecords, isEmpty);
      expect(vm.isFiftyFiftyAvailable, isTrue);
      expect(vm.isSkipAvailable, isTrue);
      expect(vm.remainingSeconds, 0);

      vm.startGame(
        questions: <Question>[_makeQuestion(3)],
        secondsPerQuestion: 5,
      );
      expect(vm.state, GameState.playing);
      expect(vm.remainingSeconds, 5);
      expect(createdTimers.length, 3);
      expect(createdTimers.last.isActive, isTrue);

      vm.reset();
      expect(createdTimers.last.isActive, isFalse);
      expect(vm.state, GameState.setup);
    });

    test('rejects invalid operations without mutating ViewModel state', () {
      final GameViewModel vm = GameViewModel(enableAutoTimer: false);
      addTearDown(vm.dispose);

      expect(
        () => vm.submitAnswer('Anything'),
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
    });
  });
}
