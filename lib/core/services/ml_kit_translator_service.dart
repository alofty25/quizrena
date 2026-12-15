import 'package:google_mlkit_translation/google_mlkit_translation.dart';

import 'translator_service.dart';

/// [TranslatorService] backed by Google ML Kit, runs on the device.
class MlKitTranslatorService implements TranslatorService {
  static const Duration _downloadTimeout = Duration(minutes: 3);

  final OnDeviceTranslatorModelManager _models =
      OnDeviceTranslatorModelManager();
  final OnDeviceTranslator _translator = OnDeviceTranslator(
    sourceLanguage: TranslateLanguage.english,
    targetLanguage: TranslateLanguage.arabic,
  );

  final String _model = TranslateLanguage.arabic.bcpCode;

  @override
  Future<bool> isModelReady() => _models.isModelDownloaded(_model);

  // The player sees the size first, so mobile data is allowed. Offline,
  // ML Kit waits for a connection instead of failing, hence the timeout.
  @override
  Future<void> downloadModel() async {
    final bool done = await _models
        .downloadModel(_model, isWifiRequired: false)
        .timeout(_downloadTimeout);
    if (!done) {
      throw StateError('The Arabic model was not downloaded');
    }
  }

  @override
  Future<String> translate(String text) => _translator.translateText(text);

  @override
  Future<void> dispose() => _translator.close();
}
