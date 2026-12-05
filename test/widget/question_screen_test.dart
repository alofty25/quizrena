import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';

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
    }) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      home: long
          ? QuestionScreen(questionText: _longQuestion, options: _longOptions)
          : const QuestionScreen(),
    ),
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

  group('answer states', () {
    testWidgets('select, reveal wrong, then reset', (tester) async {
      await _pump(tester, size: _phonePortrait);

      await tester.tap(find.byType(AnswerOption).at(0));
      await tester.pump();
      expect(_stateOf(tester, 0), AnswerState.selected);

      await tester.tap(find.byType(AnswerOption).at(0));
      await tester.pump();
      expect(_stateOf(tester, 0), AnswerState.wrong);
      expect(_stateOf(tester, 1), AnswerState.correct);

      await tester.tap(find.byType(AnswerOption).at(2));
      await tester.pump();
      expect(_stateOf(tester, 0), AnswerState.idle);
      expect(_stateOf(tester, 1), AnswerState.idle);
    });

    testWidgets('50/50 removes two wrong answers', (tester) async {
      await _pump(tester, size: _phonePortrait);

      await tester.tap(find.text('50/50'));
      await tester.pump();

      final int eliminated = <int>[
        for (int i = 0; i < 4; i++)
          if (_stateOf(tester, i) == AnswerState.eliminated) i,
      ].length;
      expect(eliminated, 2);
      expect(_stateOf(tester, 1), isNot(AnswerState.eliminated));
    });
  });
}
