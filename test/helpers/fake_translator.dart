import 'dart:async';

import 'package:quizrena/core/services/translator_service.dart';

/// Translates by putting "ع " before the text, with switches for the failures.
class FakeTranslator implements TranslatorService {
  FakeTranslator({this.modelReady = true});

  bool modelReady;
  bool failDownload = false;
  bool failTranslation = false;

  /// Set one to keep the download or the translations waiting.
  Completer<void>? downloadGate;
  Completer<void>? translationGate;

  /// Fixed answers, for texts that need a special translation.
  final Map<String, String> answers = {};

  int downloads = 0;
  final List<String> translated = [];

  @override
  Future<bool> isModelReady() async => modelReady;

  @override
  Future<void> downloadModel() async {
    downloads++;
    await downloadGate?.future;
    if (failDownload) {
      throw StateError('no connection');
    }
    modelReady = true;
  }

  @override
  Future<String> translate(String text) async {
    translated.add(text);
    await translationGate?.future;
    if (failTranslation) {
      throw StateError('no model');
    }
    return answers[text] ?? 'ع $text';
  }

  @override
  Future<void> dispose() async {}
}
