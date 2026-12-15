import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/data/repositories/translation_repository.dart';
import 'package:quizrena/viewmodels/question_language_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_translator.dart';

void main() {
  late FakeTranslator translator;
  late QuestionLanguageViewModel viewModel;

  QuestionLanguageViewModel build() => QuestionLanguageViewModel(
    repository: TranslationRepository(translator: translator),
  );

  Future<String?> saved() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(StorageKeys.questionLanguage);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    translator = FakeTranslator(modelReady: false);
    viewModel = build();
  });

  test('starts in English', () async {
    await viewModel.loadLanguage();

    expect(viewModel.language, QuestionLanguage.english);
  });

  test('the choice is saved and restored', () async {
    await viewModel.select(QuestionLanguage.arabic);

    final restarted = build();
    await restarted.loadLanguage();
    expect(restarted.language, QuestionLanguage.arabic);

    await restarted.select(QuestionLanguage.english);
    expect(await saved(), 'english');
  });

  test('the model is downloaded only when it is missing', () async {
    await viewModel.select(QuestionLanguage.arabic);
    await viewModel.select(QuestionLanguage.english);
    await viewModel.select(QuestionLanguage.arabic);

    expect(translator.downloads, 1);
    expect(viewModel.language, QuestionLanguage.arabic);
  });

  test('rounds stay in English until the download ends', () async {
    translator.downloadGate = Completer<void>();
    final Future<void> selecting = viewModel.select(QuestionLanguage.arabic);
    await pumpEventQueue();

    expect(viewModel.isDownloading, isTrue);
    expect(viewModel.selected, QuestionLanguage.arabic);
    expect(viewModel.language, QuestionLanguage.english);

    translator.downloadGate!.complete();
    await selecting;

    expect(viewModel.isDownloading, isFalse);
    expect(viewModel.language, QuestionLanguage.arabic);
  });

  test('a failed download returns to English and can be retried', () async {
    translator.failDownload = true;
    await viewModel.select(QuestionLanguage.arabic);

    expect(viewModel.hasFailed, isTrue);
    expect(viewModel.selected, QuestionLanguage.english);
    expect(await saved(), isNull);

    translator.failDownload = false;
    await viewModel.select(QuestionLanguage.arabic);

    expect(viewModel.hasFailed, isFalse);
    expect(viewModel.language, QuestionLanguage.arabic);
  });

  test('going back to English during the download is respected', () async {
    translator.downloadGate = Completer<void>();
    final Future<void> selecting = viewModel.select(QuestionLanguage.arabic);
    await pumpEventQueue();

    await viewModel.select(QuestionLanguage.english);
    translator.downloadGate!.complete();
    await selecting;

    expect(viewModel.selected, QuestionLanguage.english);
    expect(await saved(), 'english');
  });
}
