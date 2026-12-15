import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/repositories/translation_repository.dart';
import 'package:quizrena/main.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/viewmodels/question_language_viewmodel.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_translator.dart';

class _FakeTts implements TtsService {
  final List<String> spoken = [];

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

const String _badge = 'powered by Google Translate';

void main() {
  late FakeTranslator translator;
  late GameViewModel game;
  late _FakeTts tts;
  late QuestionLanguageViewModel language;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      StorageKeys.questionLanguage: 'arabic',
    });
    translator = FakeTranslator();
    game = GameViewModel(enableAutoTimer: false);
    tts = _FakeTts();
    language = QuestionLanguageViewModel(
      repository: TranslationRepository(translator: translator),
    );
  });

  /// Opens Game Setup with Arabic saved and presses Start.
  Future<void> startRound(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await language.loadLanguage();
    await tester.pumpWidget(
      QuizrenaApp(
        themeViewModel: ThemeViewModel(),
        settingsViewModel: SettingsViewModel(),
        questionLanguageViewModel: language,
        authSession: AuthSessionViewModel(
          initialStatus: AuthStatus.authenticated,
        ),
        gameViewModel: game,
        ttsService: tts,
        initialRoute: AppRoutes.gameSetup,
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pump();
  }

  Finder option(String text) => find.widgetWithText(AnswerOption, text);

  Future<void> answerCorrectly(WidgetTester tester) async {
    final Question question = game.currentQuestion!;
    await tester.tap(option(question.displayOption(question.correctAnswer)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit answer'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the questions in Arabic, right to left', (tester) async {
    await startRound(tester);
    await tester.pumpAndSettle();

    final Question question = game.currentQuestion!;
    final Finder text = find.text('ع ${question.question}');
    expect(text, findsOneWidget);
    expect(tester.widget<Text>(text).textDirection, TextDirection.rtl);
    expect(find.text(_badge), findsOneWidget);
    expect(tts.spoken, isEmpty);
  });

  testWidgets('a correct answer scores', (tester) async {
    await startRound(tester);
    await tester.pumpAndSettle();

    await answerCorrectly(tester);

    expect(game.answerRecords.single.isCorrect, isTrue);
    expect(game.score, greaterThan(0));
  });

  testWidgets('results review and Play again stay in Arabic', (tester) async {
    await startRound(tester);
    await tester.pumpAndSettle();
    final Question first = game.currentQuestion!;
    while (find.byType(QuestionScreen).evaluate().isNotEmpty) {
      await answerCorrectly(tester);
    }

    expect(find.byType(ResultsScreen), findsOneWidget);
    expect(find.text(first.displayQuestion), findsOneWidget);

    final int calls = translator.translated.length;
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();

    expect(find.byType(QuestionScreen), findsOneWidget);
    expect(find.text(first.displayQuestion), findsOneWidget);
    expect(translator.translated, hasLength(calls));
  });

  testWidgets('Play again follows a switch back to English', (tester) async {
    await startRound(tester);
    await tester.pumpAndSettle();
    final Question first = game.currentQuestion!;
    while (find.byType(QuestionScreen).evaluate().isNotEmpty) {
      await answerCorrectly(tester);
    }

    await language.select(QuestionLanguage.english);
    await tester.tap(find.text('Play again'));
    await tester.pumpAndSettle();

    expect(find.text(first.question), findsOneWidget);
    expect(find.text(_badge), findsNothing);
  });

  testWidgets('a failed translation starts in English', (tester) async {
    translator.failTranslation = true;
    await startRound(tester);
    await tester.pumpAndSettle();

    expect(find.byType(QuestionScreen), findsOneWidget);
    expect(find.text(game.currentQuestion!.question), findsOneWidget);
    expect(find.text(_badge), findsNothing);
    expect(tts.spoken, isNotEmpty);
  });

  testWidgets('a slow translation starts in English', (tester) async {
    translator.translationGate = Completer<void>();
    await startRound(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Preparing questions...'), findsOneWidget);
    expect(find.byType(QuestionScreen), findsNothing);

    await tester.pump(QuestionLanguageViewModel.prepareTimeout);
    await tester.pumpAndSettle();

    expect(find.text('Preparing questions...'), findsNothing);
    expect(find.byType(QuestionScreen), findsOneWidget);
    expect(find.text(game.currentQuestion!.question), findsOneWidget);
  });
}
