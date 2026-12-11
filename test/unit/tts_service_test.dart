import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/core/services/flutter_tts_service.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QuestionSpeechFormatter', () {
    test('formats question then A B C D options in order', () {
      final String result = QuestionSpeechFormatter.format(
        question: 'Which planet has the most confirmed moons?',
        options: <String>['Jupiter', 'Saturn', 'Uranus', 'Neptune'],
      );

      expect(
        result,
        'Which planet has the most confirmed moons? '
        'A: Jupiter. B: Saturn. C: Uranus. D: Neptune.',
      );
    });

    test('preserves stable shuffled order from Question model', () {
      final Question question = Question.fromJson(<String, dynamic>{
        'category': 'Science',
        'type': 'multiple',
        'difficulty': 'easy',
        'question': 'What is H2O',
        'correct_answer': 'Water',
        'incorrect_answers': <String>['Oxygen', 'Hydrogen', 'Helium'],
      }, random: Random(42));

      final String result = QuestionSpeechFormatter.format(
        question: question.question,
        options: question.options,
      );

      expect(
        result,
        'What is H2O. '
        'A: ${question.options[0]}. '
        'B: ${question.options[1]}. '
        'C: ${question.options[2]}. '
        'D: ${question.options[3]}.',
      );
    });

    test('normalizes whitespace and avoids duplicate punctuation', () {
      final String result = QuestionSpeechFormatter.format(
        question: '  Is   the sky   blue?  ',
        options: <String>['Yes!', 'No.'],
      );

      expect(result, 'Is the sky blue? A: Yes! B: No.');
    });
  });

  group('SettingsViewModel', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test(
      'defaults autoReadQuestions to true and loads persisted value',
      () async {
        final SettingsViewModel vm = SettingsViewModel();
        expect(vm.autoReadQuestions, isTrue);
        expect(vm.isLoaded, isFalse);

        SharedPreferences.setMockInitialValues(<String, Object>{
          StorageKeys.autoReadQuestions: false,
        });
        await vm.loadSettings();

        expect(vm.isLoaded, isTrue);
        expect(vm.autoReadQuestions, isFalse);
      },
    );

    test(
      'setAutoReadQuestions notifies listeners and persists value',
      () async {
        final SettingsViewModel vm = SettingsViewModel();
        int notifications = 0;
        vm.addListener(() => notifications++);

        await vm.setAutoReadQuestions(false);
        expect(vm.autoReadQuestions, isFalse);
        expect(notifications, 1);

        // Setting the same value is a no-op.
        await vm.setAutoReadQuestions(false);
        expect(notifications, 1);

        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool(StorageKeys.autoReadQuestions), isFalse);

        await vm.toggleAutoReadQuestions();
        expect(vm.autoReadQuestions, isTrue);
        expect(prefs.getBool(StorageKeys.autoReadQuestions), isTrue);
      },
    );
  });

  group('FlutterTtsService', () {
    const MethodChannel channel = MethodChannel('flutter_tts');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('configures once, speaks text, and stops on demand', () async {
      final List<MethodCall> calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            calls.add(call);
            return 1;
          });

      final TtsService service = FlutterTtsService();
      await service.speak('  Hello world  ');
      await service.speak('Second question');
      await service.stop();
      await service.dispose();

      final List<String> methodNames = calls
          .map((MethodCall c) => c.method)
          .toList();
      expect(methodNames.where((String m) => m == 'setLanguage'), hasLength(1));
      expect(
        calls.where((MethodCall c) => c.method == 'speak').map((c) {
          final Object? args = c.arguments;
          return args is Map ? args['text'] : args;
        }),
        <Object?>['Hello world', 'Second question'],
      );
      expect(methodNames.where((String m) => m == 'stop'), hasLength(2));
    });

    test('stop during initialization cancels pending speak', () async {
      final Completer<void> languageCompleter = Completer<void>();
      final List<String> methodNames = <String>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            methodNames.add(call.method);
            if (call.method == 'setLanguage') {
              await languageCompleter.future;
            }
            return 1;
          });

      final TtsService service = FlutterTtsService();
      final Future<void> speakFuture = service.speak('Should be cancelled');
      await Future<void>.delayed(Duration.zero);
      await service.stop();
      languageCompleter.complete();
      await speakFuture;

      expect(methodNames, isNot(contains('speak')));
      expect(methodNames, contains('stop'));
    });

    test('handles MissingPluginException gracefully', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            throw MissingPluginException('No TTS on test host');
          });

      final TtsService service = FlutterTtsService();
      await expectLater(service.speak('Test'), completes);
      await expectLater(service.stop(), completes);
      await expectLater(service.dispose(), completes);
    });
  });
}
