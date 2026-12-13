import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/game/game_state.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';

Question _makeQuestion(int index) {
  return Question.fromJson(<String, dynamic>{
    'category': 'History',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Historical question #$index?',
    'correct_answer': 'Correct $index',
    'incorrect_answers': <String>[
      'Wrong ${index}A',
      'Wrong ${index}B',
      'Wrong ${index}C',
    ],
  }, random: Random(50 + index));
}

class _FakeClock {
  _FakeClock() : _now = DateTime.utc(2026, 12, 4, 18);

  DateTime _now;

  DateTime call() => _now;

  void advance(Duration delta) {
    _now = _now.add(delta);
  }
}

Future<void> _pumpQuestionScreen(
  WidgetTester tester, {
  required GameViewModel viewModel,
  Size size = const Size(390, 844),
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ChangeNotifierProvider<GameViewModel>.value(
      value: viewModel,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const QuestionScreen(),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'QuestionScreen preserves remaining time, score, selected answer, and question index across portrait -> landscape rotation',
    (WidgetTester tester) async {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(11),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];
      vm.startGame(questions: questions, secondsPerQuestion: 15);

      // Score Q1 immediately so score is non-zero (+150) and we are on Q2.
      vm.submitAnswer(questions[0].correctAnswer);
      expect(vm.score, 150);
      expect(vm.currentIndex, 1);

      await _pumpQuestionScreen(
        tester,
        viewModel: vm,
        size: const Size(390, 844),
      );

      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('150 pts'), findsOneWidget);
      expect(find.text('0:15'), findsOneWidget);

      // Advance timer by 4s (11s remaining) and tap an option to select it.
      clock.advance(const Duration(seconds: 4));
      vm.tickTimer();
      await tester.pump();
      expect(find.text('0:11'), findsOneWidget);

      final String chosenOption = questions[1].correctAnswer;
      await tester.tap(find.text(chosenOption));
      await tester.pump();
      expect(vm.selectedOption, chosenOption);

      final int chosenIndex = questions[1].options.indexOf(chosenOption);
      expect(
        tester
            .widget<AnswerOption>(find.byType(AnswerOption).at(chosenIndex))
            .state,
        AnswerState.selected,
      );

      final List<String> optionsBeforeRotation = List<String>.from(
        vm.visibleOptions,
      );

      // Simulate device rotation: portrait -> landscape.
      tester.view.physicalSize = const Size(844, 390);
      await tester.pump();

      // Layout switched to 2x2 grid while all active state stayed intact.
      final Offset firstTile = tester.getTopLeft(
        find.byType(AnswerOption).at(0),
      );
      final Offset secondTile = tester.getTopLeft(
        find.byType(AnswerOption).at(1),
      );
      expect(secondTile.dy, firstTile.dy);
      expect(secondTile.dx, greaterThan(firstTile.dx));

      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('0:11'), findsOneWidget);
      expect(find.text('150 pts'), findsOneWidget);
      expect(vm.selectedOption, chosenOption);
      expect(vm.isPaused, isFalse);
      expect(
        tester
            .widget<AnswerOption>(find.byType(AnswerOption).at(chosenIndex))
            .state,
        AnswerState.selected,
      );
      expect(vm.visibleOptions, orderedEquals(optionsBeforeRotation));
    },
  );

  testWidgets(
    'QuestionScreen pauses timer when backgrounded and resumes with exact remaining time',
    (WidgetTester tester) async {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(12),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      vm.startGame(
        questions: <Question>[_makeQuestion(1), _makeQuestion(2)],
        secondsPerQuestion: 15,
      );

      await _pumpQuestionScreen(tester, viewModel: vm);

      // Advance 4s in foreground -> 11s left.
      clock.advance(const Duration(seconds: 4));
      vm.tickTimer();
      await tester.pump();
      expect(find.text('0:11'), findsOneWidget);
      expect(find.byIcon(Icons.timer_outlined), findsOneWidget);

      // App becomes inactive / paused -> pauses timer.
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(vm.isPaused, isTrue);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(vm.isPaused, isTrue);

      // 30s pass while backgrounded -> remaining stays 11s.
      clock.advance(const Duration(seconds: 30));
      vm.tickTimer();
      await tester.pump();
      expect(vm.remainingSeconds, 11);
      expect(vm.currentIndex, 0);
      expect(find.text('0:11'), findsOneWidget);

      // App returns to foreground -> resumes cleanly from 11s.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(vm.isPaused, isFalse);
      expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
      expect(find.text('0:11'), findsOneWidget);
      expect(find.text('Question 1 of 2'), findsOneWidget);
    },
  );

  testWidgets(
    'QuestionScreen timeout records unanswered question, advances, and opens ResultsScreen on last question',
    (WidgetTester tester) async {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(13),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      vm.startGame(
        questions: <Question>[_makeQuestion(1), _makeQuestion(2)],
        secondsPerQuestion: 15,
      );

      await _pumpQuestionScreen(tester, viewModel: vm);
      expect(find.text('Question 1 of 2'), findsOneWidget);

      // Let Q1 expire -> recorded as timed out and automatically advances to Q2.
      clock.advance(const Duration(seconds: 15));
      vm.tickTimer();
      await tester.pump();

      expect(vm.answerRecords.length, 1);
      expect(vm.answerRecords.first.chosenAnswer, isNull);
      expect(vm.answerRecords.first.wasTimedOut, isTrue);
      expect(vm.answerRecords.first.pointsEarned, 0);
      expect(vm.currentIndex, 1);
      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('0:15'), findsOneWidget);

      // Let Q2 (final question) expire -> finishes game and opens ResultsScreen.
      clock.advance(const Duration(seconds: 15));
      vm.tickTimer();
      await tester.pumpAndSettle();

      expect(vm.state, GameState.finished);
      expect(vm.answerRecords.length, 2);
      expect(vm.answerRecords.last.wasTimedOut, isTrue);
      expect(find.byType(ResultsScreen), findsOneWidget);
    },
  );

  testWidgets(
    'QuestionScreen preserves 50/50 eliminated options and disabled lifeline buttons across rotation',
    (WidgetTester tester) async {
      final _FakeClock clock = _FakeClock();
      final GameViewModel vm = GameViewModel(
        random: Random(21),
        clock: clock.call,
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      final List<Question> questions = <Question>[
        _makeQuestion(1),
        _makeQuestion(2),
      ];
      vm.startGame(questions: questions, secondsPerQuestion: 15);

      await _pumpQuestionScreen(
        tester,
        viewModel: vm,
        size: const Size(390, 844),
      );

      // Activate 50/50 in portrait.
      await tester.tap(find.text('50/50'));
      await tester.pump();
      expect(vm.isFiftyFiftyAvailable, isFalse);
      expect(vm.eliminatedOptions.length, 2);
      final Set<String> eliminatedBefore = Set<String>.from(
        vm.eliminatedOptions,
      );

      // Rotate to landscape -> eliminated options and disabled 50/50 button persist.
      tester.view.physicalSize = const Size(844, 390);
      await tester.pump();

      expect(vm.eliminatedOptions, equals(eliminatedBefore));
      final int eliminatedCount = <int>[
        for (int i = 0; i < 4; i++)
          if (tester
                  .widget<AnswerOption>(find.byType(AnswerOption).at(i))
                  .state ==
              AnswerState.eliminated)
            i,
      ].length;
      expect(eliminatedCount, 2);

      final Finder fiftyFiftyButton = find.ancestor(
        of: find.text('50/50'),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(
        tester.widget<ButtonStyleButton>(fiftyFiftyButton).onPressed,
        isNull,
      );

      // Use Skip in landscape, then rotate back to portrait -> Skip stays disabled on Q2.
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(vm.currentIndex, 1);
      expect(vm.isSkipAvailable, isFalse);
      expect(vm.answerRecords.first.usedFiftyFifty, isTrue);
      expect(vm.answerRecords.first.wasSkipped, isTrue);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();

      expect(find.text('Question 2 of 2'), findsOneWidget);
      final Finder skipButton = find.ancestor(
        of: find.text('Skip'),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(tester.widget<ButtonStyleButton>(skipButton).onPressed, isNull);
      expect(
        tester.widget<ButtonStyleButton>(fiftyFiftyButton).onPressed,
        isNull,
      );
    },
  );
}
