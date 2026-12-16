import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/data/repositories/translation_repository.dart';
import 'package:quizrena/viewmodels/question_language_viewmodel.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/views/screens/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_translator.dart';

void main() {
  late FakeTranslator translator;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    translator = FakeTranslator(modelReady: false);
  });

  Future<void> pumpSettings(WidgetTester tester) {
    return tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsViewModel()),
          ChangeNotifierProvider(
            create: (_) => QuestionLanguageViewModel(
              repository: TranslationRepository(translator: translator),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
  }

  Set<QuestionLanguage> selection(WidgetTester tester) {
    return tester
        .widget<SegmentedButton<QuestionLanguage>>(
          find.byType(SegmentedButton<QuestionLanguage>),
        )
        .selected;
  }

  testWidgets('shows the download, then Arabic selected', (tester) async {
    translator.downloadGate = Completer<void>();
    await pumpSettings(tester);

    await tester.tap(find.text('ع'));
    await tester.pump();
    expect(find.text('Downloading Arabic (about 30 MB)'), findsOneWidget);

    translator.downloadGate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Downloading Arabic (about 30 MB)'), findsNothing);
    expect(selection(tester), {QuestionLanguage.arabic});
  });

  testWidgets('a failed download goes back to En with Retry', (tester) async {
    translator.failDownload = true;
    await pumpSettings(tester);

    await tester.tap(find.text('ع'));
    await tester.pumpAndSettle();

    expect(selection(tester), {QuestionLanguage.english});
    expect(
      find.text("Couldn't download Arabic. Check your connection."),
      findsOneWidget,
    );

    translator.failDownload = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(selection(tester), {QuestionLanguage.arabic});
    expect(find.text('Retry'), findsNothing);
  });
}
