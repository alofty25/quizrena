import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';

class _FakeTtsService implements TtsService {
  final List<String> spokenTexts = <String>[];
  int stopCount = 0;
  int disposeCount = 0;

  @override
  Future<void> speak(String text) async {
    spokenTexts.add(text);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

Question _makeQuestion(int seed) {
  return Question.fromJson(<String, dynamic>{
    'category': 'Science',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Question $seed?',
    'correct_answer': 'Right $seed',
    'incorrect_answers': <String>[
      'Wrong ${seed}A',
      'Wrong ${seed}B',
      'Wrong ${seed}C',
    ],
  }, random: Random(seed));
}

Future<void> _pumpQuestionScreen(
  WidgetTester tester, {
  required _FakeTtsService tts,
  required SettingsViewModel settings,
  Question? question,
  Size size = const Size(420, 860),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<TtsService>.value(value: tts),
        ChangeNotifierProvider<SettingsViewModel>.value(value: settings),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: QuestionScreen(question: question),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'reads question and A..D options in stable shuffled order when auto-read is on',
    (WidgetTester tester) async {
      final _FakeTtsService tts = _FakeTtsService();
      final SettingsViewModel settings = SettingsViewModel(
        initialAutoReadQuestions: true,
      );
      final Question question = _makeQuestion(99);

      await _pumpQuestionScreen(
        tester,
        tts: tts,
        settings: settings,
        question: question,
      );

      expect(tts.spokenTexts, hasLength(1));
      expect(
        tts.spokenTexts.single,
        'Question 99? '
        'A: ${question.options[0]}. '
        'B: ${question.options[1]}. '
        'C: ${question.options[2]}. '
        'D: ${question.options[3]}.',
      );
    },
  );

  testWidgets('does not speak when auto-read setting is off', (
    WidgetTester tester,
  ) async {
    final _FakeTtsService tts = _FakeTtsService();
    final SettingsViewModel settings = SettingsViewModel(
      initialAutoReadQuestions: false,
    );

    await _pumpQuestionScreen(
      tester,
      tts: tts,
      settings: settings,
      question: _makeQuestion(1),
    );

    expect(tts.spokenTexts, isEmpty);
  });

  testWidgets('stops speaking immediately when an answer is chosen', (
    WidgetTester tester,
  ) async {
    final _FakeTtsService tts = _FakeTtsService();
    final SettingsViewModel settings = SettingsViewModel(
      initialAutoReadQuestions: true,
    );

    await _pumpQuestionScreen(
      tester,
      tts: tts,
      settings: settings,
      question: _makeQuestion(2),
    );
    expect(tts.spokenTexts, hasLength(1));
    final int stopsBeforeTap = tts.stopCount;

    await tester.tap(find.byType(AnswerOption).first);
    await tester.pump();

    expect(tts.stopCount, greaterThan(stopsBeforeTap));
  });

  testWidgets('stops speaking immediately when player skips or leaves', (
    WidgetTester tester,
  ) async {
    final _FakeTtsService tts = _FakeTtsService();
    final SettingsViewModel settings = SettingsViewModel(
      initialAutoReadQuestions: true,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<TtsService>.value(value: tts),
          ChangeNotifierProvider<SettingsViewModel>.value(value: settings),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (BuildContext context) {
              return Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            QuestionScreen(question: _makeQuestion(3)),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tts.spokenTexts, hasLength(1));

    // Skip stops reading.
    final int stopsBeforeSkip = tts.stopCount;
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(tts.stopCount, greaterThan(stopsBeforeSkip));

    // Closing the screen stops reading and does not dispose the shared service.
    final int stopsBeforeClose = tts.stopCount;
    await tester.tap(find.byTooltip('Quit game'));
    await tester.pumpAndSettle();
    expect(tts.stopCount, greaterThan(stopsBeforeClose));
    expect(tts.disposeCount, 0);
  });

  testWidgets('does not re-read on rotation and reads when question updates', (
    WidgetTester tester,
  ) async {
    final _FakeTtsService tts = _FakeTtsService();
    final SettingsViewModel settings = SettingsViewModel(
      initialAutoReadQuestions: true,
    );
    final Question first = _makeQuestion(10);
    final Question second = _makeQuestion(20);

    await _pumpQuestionScreen(
      tester,
      tts: tts,
      settings: settings,
      question: first,
      size: const Size(420, 860),
    );
    expect(tts.spokenTexts, hasLength(1));

    // Rotate to landscape: should not re-speak the same question.
    tester.view.physicalSize = const Size(860, 420);
    await tester.pump();
    expect(tts.spokenTexts, hasLength(1));

    // Advance to a new question: stops old and reads the new one.
    await _pumpQuestionScreen(
      tester,
      tts: tts,
      settings: settings,
      question: second,
      size: const Size(860, 420),
    );
    expect(tts.stopCount, greaterThan(0));
    expect(tts.spokenTexts, hasLength(2));
    expect(tts.spokenTexts.last, startsWith('Question 20? '));
  });
}
