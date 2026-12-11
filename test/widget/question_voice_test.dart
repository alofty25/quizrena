import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';

class _FakeTtsService implements TtsService {
  int speakCount = 0;
  int stopCount = 0;

  @override
  Future<void> speak(String text) async {
    speakCount++;
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> dispose() async {}
}

class _FakePermissionService implements MicrophonePermissionService {
  _FakePermissionService({
    this.initialStatus = MicrophonePermissionState.granted,
    this.requestResult = MicrophonePermissionState.granted,
  });

  MicrophonePermissionState initialStatus;
  MicrophonePermissionState requestResult;
  int checkCount = 0;
  int requestCount = 0;
  int openSettingsCount = 0;

  @override
  Future<MicrophonePermissionState> checkStatus() async {
    checkCount++;
    return initialStatus;
  }

  @override
  Future<MicrophonePermissionState> requestPermission() async {
    requestCount++;
    initialStatus = requestResult;
    return requestResult;
  }

  @override
  Future<bool> openSettings() async {
    openSettingsCount++;
    return true;
  }
}

class _FakeSpeechService implements SpeechRecognitionService {
  bool startResult = true;
  int startCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;
  bool _listening = false;

  void Function(SpeechTranscript transcript)? _onResult;
  void Function(bool isListening)? _onListeningChanged;
  void Function(SpeechFailureReason reason, String message)? _onError;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initialize() async => startResult;

  @override
  Future<bool> startListening({
    required void Function(SpeechTranscript transcript) onResult,
    void Function(bool isListening)? onListeningChanged,
    void Function(SpeechFailureReason reason, String message)? onError,
    Duration listenFor = const Duration(seconds: 8),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    startCalls++;
    _onResult = onResult;
    _onListeningChanged = onListeningChanged;
    _onError = onError;
    _listening = startResult;
    return startResult;
  }

  @override
  Future<void> stopListening() async {
    stopCalls++;
    _listening = false;
    _onListeningChanged?.call(false);
  }

  @override
  Future<void> cancelListening() async {
    cancelCalls++;
    _listening = false;
  }

  @override
  Future<void> dispose() async {}

  void emitTranscript(
    String words, {
    bool isFinal = true,
    List<String> alternates = const <String>[],
  }) {
    _onResult?.call(
      SpeechTranscript(words: words, isFinal: isFinal, alternates: alternates),
    );
    if (isFinal) {
      _listening = false;
    }
  }

  void emitError(SpeechFailureReason reason, [String message = 'error']) {
    _listening = false;
    _onError?.call(reason, message);
  }
}

Question _makeQuestion(int seed) {
  return Question.fromJson(<String, dynamic>{
    'category': 'Science',
    'type': 'multiple',
    'difficulty': 'medium',
    'question': 'Which planet has the most moons?',
    'correct_answer': 'Saturn',
    'incorrect_answers': <String>['Jupiter', 'Uranus', 'Neptune'],
  }, random: Random(seed));
}

Future<void> _pumpQuestion(
  WidgetTester tester, {
  required _FakeSpeechService speech,
  required _FakePermissionService permissions,
  _FakeTtsService? tts,
  Question? question,
  List<String>? options,
}) async {
  tester.view.physicalSize = const Size(420, 860);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<TtsService>.value(value: tts ?? _FakeTtsService()),
        ChangeNotifierProvider<SettingsViewModel>(
          create: (_) => SettingsViewModel(initialAutoReadQuestions: true),
        ),
        Provider<SpeechRecognitionService>.value(value: speech),
        Provider<MicrophonePermissionService>.value(value: permissions),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: QuestionScreen(
          question: question,
          options:
              options ??
              const <String>['Jupiter', 'Saturn', 'Uranus', 'Neptune'],
        ),
      ),
    ),
  );
}

AnswerState _stateOf(WidgetTester tester, int index) =>
    tester.widget<AnswerOption>(find.byType(AnswerOption).at(index)).state;

void main() {
  testWidgets('saying "option B" selects the second option and stops TTS', (
    WidgetTester tester,
  ) async {
    final _FakeSpeechService speech = _FakeSpeechService();
    final _FakePermissionService permissions = _FakePermissionService();
    final _FakeTtsService tts = _FakeTtsService();

    await _pumpQuestion(
      tester,
      speech: speech,
      permissions: permissions,
      tts: tts,
    );

    final int stopsBeforeMic = tts.stopCount;
    await tester.tap(find.byTooltip('Answer by voice'));
    await tester.pump();

    expect(tts.stopCount, greaterThan(stopsBeforeMic));
    expect(speech.startCalls, 1);
    expect(find.textContaining('Listening'), findsOneWidget);

    speech.emitTranscript('option B');
    await tester.pump();

    expect(_stateOf(tester, 1), AnswerState.selected);
    expect(find.textContaining('Listening'), findsNothing);
  });

  testWidgets(
    'saying the answer text selects the matching option in shuffled order',
    (WidgetTester tester) async {
      final _FakeSpeechService speech = _FakeSpeechService();
      final _FakePermissionService permissions = _FakePermissionService();
      final Question question = _makeQuestion(7);
      final int saturnIndex = question.options.indexOf('Saturn');

      await _pumpQuestion(
        tester,
        speech: speech,
        permissions: permissions,
        question: question,
      );

      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();

      speech.emitTranscript('Saturn');
      await tester.pump();

      expect(_stateOf(tester, saturnIndex), AnswerState.selected);

      // Saying it a second time runs the same logic as a second tap (reveals).
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      speech.emitTranscript('Saturn');
      await tester.pump();

      expect(_stateOf(tester, saturnIndex), AnswerState.correct);
      final IconButton micButton = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.mic_rounded),
      );
      expect(micButton.onPressed, isNull);
    },
  );

  testWidgets(
    'shows friendly retry prompt when spoken input is not understood',
    (WidgetTester tester) async {
      final _FakeSpeechService speech = _FakeSpeechService();
      final _FakePermissionService permissions = _FakePermissionService();

      await _pumpQuestion(tester, speech: speech, permissions: permissions);

      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();

      speech.emitTranscript('banana smoothie');
      await tester.pump();

      expect(_stateOf(tester, 0), AnswerState.idle);
      expect(_stateOf(tester, 1), AnswerState.idle);
      expect(find.textContaining("Didn't catch that"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      // Tapping Try again restarts speech recognition cleanly.
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(speech.startCalls, 2);

      speech.emitError(SpeechFailureReason.noMatch);
      await tester.pump();
      expect(find.textContaining("Didn't catch that"), findsOneWidget);
    },
  );

  testWidgets(
    'shows microphone explanation dialog before requesting denied permission',
    (WidgetTester tester) async {
      final _FakeSpeechService speech = _FakeSpeechService();
      final _FakePermissionService permissions = _FakePermissionService(
        initialStatus: MicrophonePermissionState.denied,
        requestResult: MicrophonePermissionState.granted,
      );

      await _pumpQuestion(tester, speech: speech, permissions: permissions);

      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pumpAndSettle();

      expect(find.text('Allow microphone access'), findsOneWidget);
      expect(permissions.requestCount, 0);
      expect(speech.startCalls, 0);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(permissions.requestCount, 1);
      expect(speech.startCalls, 1);
    },
  );

  testWidgets(
    'prompts to open settings when microphone permission is permanently denied',
    (WidgetTester tester) async {
      final _FakeSpeechService speech = _FakeSpeechService();
      final _FakePermissionService permissions = _FakePermissionService(
        initialStatus: MicrophonePermissionState.permanentlyDenied,
      );

      await _pumpQuestion(tester, speech: speech, permissions: permissions);

      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pumpAndSettle();

      expect(find.text('Microphone access is off'), findsOneWidget);

      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();

      expect(permissions.openSettingsCount, 1);
      expect(speech.startCalls, 0);
    },
  );

  testWidgets('cancels active listening when leaving the screen', (
    WidgetTester tester,
  ) async {
    final _FakeSpeechService speech = _FakeSpeechService();
    final _FakePermissionService permissions = _FakePermissionService();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<TtsService>.value(value: _FakeTtsService()),
          ChangeNotifierProvider<SettingsViewModel>(
            create: (_) => SettingsViewModel(initialAutoReadQuestions: false),
          ),
          Provider<SpeechRecognitionService>.value(value: speech),
          Provider<MicrophonePermissionService>.value(value: permissions),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const QuestionScreen(),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Answer by voice'));
    await tester.pump();
    expect(speech.startCalls, 1);

    await tester.tap(find.byTooltip('Quit game'));
    await tester.pumpAndSettle();
    expect(speech.cancelCalls, greaterThan(0));
  });
}
