import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/game/game_state.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/sample_data/sample_questions.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';

const Size _phonePortrait = Size(390, 844);
const Size _phoneLandscape = Size(844, 390);
const Size _smallLandscape = Size(568, 360);
const Size _tablet = Size(800, 1280);
const Size _smallPhone = Size(360, 640);

final String _longQuestion = List<String>.filled(
  12,
  'Which of the following historical events happened first?',
).join(' ');
final List<String> _longOptions = List<String>.generate(
  4,
  (int i) =>
      'Answer ${i + 1}: ${List<String>.filled(10, 'a very long option').join(', ')}',
);

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  ThemeData? theme,
  bool long = false,
  GameViewModel? viewModel,
  List<Question>? initialQuestions,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final Widget screen = long
      ? QuestionScreen(questionText: _longQuestion, options: _longOptions)
      : QuestionScreen(initialQuestions: initialQuestions);

  final Widget app = MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    home: screen,
  );

  await tester.pumpWidget(
    viewModel != null
        ? ChangeNotifierProvider<GameViewModel>.value(
            value: viewModel,
            child: app,
          )
        : app,
  );
}

Offset _tile(WidgetTester tester, int index) =>
    tester.getTopLeft(find.byType(AnswerOption).at(index));

AnswerState _stateOf(WidgetTester tester, int index) =>
    tester.widget<AnswerOption>(find.byType(AnswerOption).at(index)).state;

void main() {
  group('answer layout', () {
    testWidgets('uses one column on a phone in portrait', (tester) async {
      await _pump(tester, size: _phonePortrait);

      expect(_tile(tester, 1).dx, _tile(tester, 0).dx);
      expect(_tile(tester, 1).dy, greaterThan(_tile(tester, 0).dy));
      expect(_tile(tester, 3).dx, _tile(tester, 0).dx);
    });

    for (final MapEntry<String, Size> entry in <String, Size>{
      'phone in landscape': _phoneLandscape,
      'narrow phone in landscape': _smallLandscape,
      'tablet in portrait': _tablet,
    }.entries) {
      testWidgets('uses a 2x2 grid on ${entry.key}', (tester) async {
        await _pump(tester, size: entry.value);

        // A and B share a row, C and D share the next one.
        expect(_tile(tester, 1).dy, _tile(tester, 0).dy);
        expect(_tile(tester, 1).dx, greaterThan(_tile(tester, 0).dx));
        expect(_tile(tester, 2).dx, _tile(tester, 0).dx);
        expect(_tile(tester, 2).dy, greaterThan(_tile(tester, 0).dy));
        expect(_tile(tester, 3).dy, _tile(tester, 2).dy);
      });
    }
  });

  group('long text', () {
    for (final MapEntry<String, Size> entry in <String, Size>{
      'small phone': _smallPhone,
      'phone in landscape': _smallLandscape,
      'tablet': _tablet,
    }.entries) {
      testWidgets('does not overflow on ${entry.key}', (tester) async {
        await _pump(tester, size: entry.value, long: true);

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('theme', () {
    testWidgets('builds in dark mode', (tester) async {
      await _pump(tester, size: _phonePortrait, theme: AppTheme.darkTheme);

      expect(tester.takeException(), isNull);
      expect(find.byType(AnswerOption), findsNWidgets(4));
    });
  });

  group('GameViewModel integration', () {
    testWidgets(
      'selects, submits through GameViewModel, updates score, and opens ResultsScreen',
      (tester) async {
        final GameViewModel vm = GameViewModel(
          random: Random(7),
          enableAutoTimer: false,
        );
        addTearDown(vm.dispose);

        final List<Question> questions = <Question>[
          buildInlineQuestion(
            questionText: 'Q1: Largest planet?',
            options: const <String>['Mars', 'Jupiter', 'Venus', 'Mercury'],
            correctIndex: 1,
          ),
          buildInlineQuestion(
            questionText: 'Q2: Chemical symbol for gold?',
            options: const <String>['Au', 'Ag', 'Gd', 'Go'],
            correctIndex: 0,
          ),
        ];
        vm.startGame(questions: questions, secondsPerQuestion: 15);

        await _pump(tester, size: _phonePortrait, viewModel: vm);

        expect(find.text('Question 1 of 2'), findsOneWidget);
        expect(find.text('0 pts'), findsOneWidget);
        expect(find.text('Submit answer'), findsNothing);

        // First tap highlights the option and shows Submit answer.
        await tester.tap(find.text('Jupiter'));
        await tester.pump();
        expect(_stateOf(tester, 1), AnswerState.selected);
        expect(vm.selectedOption, 'Jupiter');
        expect(find.text('Submit answer'), findsOneWidget);

        // Second tap submits the selected answer and advances to Q2 with score.
        await tester.tap(find.text('Jupiter'));
        await tester.pump();
        expect(vm.currentIndex, 1);
        expect(vm.score, 150);
        expect(vm.currentStreak, 1);
        expect(find.text('Question 2 of 2'), findsOneWidget);
        expect(find.text('150 pts'), findsOneWidget);

        // Submit Q2 using the Submit answer button -> finishes and opens ResultsScreen.
        await tester.tap(find.text('Au'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Submit answer'));
        await tester.pumpAndSettle();

        expect(vm.state, GameState.finished);
        expect(vm.score, 320); // 150 + (100 base + 50 time + 20 streak)
        expect(find.byType(ResultsScreen), findsOneWidget);
        expect(find.text('320'), findsOneWidget);
      },
    );

    testWidgets('50/50 removes two wrong answers and disables itself', (
      tester,
    ) async {
      await _pump(tester, size: _phonePortrait);

      await tester.tap(find.text('50/50'));
      await tester.pump();

      final int eliminated = <int>[
        for (int i = 0; i < 4; i++)
          if (_stateOf(tester, i) == AnswerState.eliminated) i,
      ].length;
      expect(eliminated, 2);
      expect(_stateOf(tester, 1), isNot(AnswerState.eliminated));

      // Button is disabled after one use.
      final Finder fiftyFiftyButton = find.ancestor(
        of: find.text('50/50'),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(
        tester.widget<ButtonStyleButton>(fiftyFiftyButton).onPressed,
        isNull,
      );
    });

    testWidgets('skip records skipped question, advances, and disables Skip', (
      tester,
    ) async {
      final GameViewModel vm = GameViewModel(
        random: Random(3),
        enableAutoTimer: false,
      );
      addTearDown(vm.dispose);

      vm.startGame(
        questions: buildSampleQuestions(count: 2, random: Random(3)),
        secondsPerQuestion: 15,
      );

      await _pump(tester, size: _phonePortrait, viewModel: vm);
      expect(find.text('Question 1 of 2'), findsOneWidget);

      await tester.tap(find.text('Skip'));
      await tester.pump();

      expect(vm.currentIndex, 1);
      expect(vm.answerRecords.length, 1);
      expect(vm.answerRecords.first.wasSkipped, isTrue);
      expect(vm.isSkipAvailable, isFalse);
      expect(find.text('Question 2 of 2'), findsOneWidget);

      final Finder skipButton = find.ancestor(
        of: find.text('Skip'),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(tester.widget<ButtonStyleButton>(skipButton).onPressed, isNull);
    });
  });
}
