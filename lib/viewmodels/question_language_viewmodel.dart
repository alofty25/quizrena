import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/storage_keys.dart';
import '../data/models/question_model.dart';
import '../data/repositories/translation_repository.dart';

enum QuestionLanguage { english, arabic }

/// Language the questions are shown in, and the download of the Arabic model.
///
/// The choice is saved like the theme. Arabic only becomes the [language]
/// once its model is on the device, until then rounds are in English.
class QuestionLanguageViewModel extends ChangeNotifier {
  QuestionLanguageViewModel({required this._repository});

  /// Longest wait before a round starts in English instead.
  static const Duration prepareTimeout = Duration(seconds: 10);

  final TranslationRepository _repository;

  QuestionLanguage _language = QuestionLanguage.english;
  bool _waitingForModel = false;
  bool _isDownloading = false;
  bool _hasFailed = false;

  QuestionLanguage get language => _language;

  /// What the settings button shows, already Arabic during the download.
  QuestionLanguage get selected =>
      _waitingForModel ? QuestionLanguage.arabic : _language;

  bool get isDownloading => _isDownloading;

  /// Whether the last download failed, so the player can retry.
  bool get hasFailed => _hasFailed;

  Future<void> loadLanguage() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? stored = prefs.getString(StorageKeys.questionLanguage);
    _language = stored == QuestionLanguage.arabic.name
        ? QuestionLanguage.arabic
        : QuestionLanguage.english;
    notifyListeners();
  }

  Future<void> select(QuestionLanguage language) {
    return language == QuestionLanguage.arabic
        ? _selectArabic()
        : _selectEnglish();
  }

  Future<void> _selectEnglish() async {
    _waitingForModel = false;
    _hasFailed = false;
    await _save(QuestionLanguage.english);
  }

  Future<void> _selectArabic() async {
    if (selected == QuestionLanguage.arabic) {
      return;
    }
    _waitingForModel = true;
    _hasFailed = false;
    notifyListeners();

    // Back to English and to Arabic again: the first download is still going
    if (_isDownloading) {
      return;
    }

    bool ready = false;
    try {
      ready = await _repository.isModelReady();
      if (!ready) {
        _isDownloading = true;
        notifyListeners();
        await _repository.downloadModel();
        ready = true;
      }
    } catch (error) {
      debugPrint('Arabic model not available: $error');
    }
    _isDownloading = false;

    // The player went back to English in the meantime
    if (!_waitingForModel) {
      notifyListeners();
      return;
    }
    _waitingForModel = false;
    if (ready) {
      await _save(QuestionLanguage.arabic);
    } else {
      _hasFailed = true;
      notifyListeners();
    }
  }

  /// [questions] in the chosen language. Falls back to English when the
  /// translation fails or takes too long.
  Future<List<Question>> prepareRound(List<Question> questions) async {
    // Play again can bring questions translated for the last round
    final List<Question> original = [
      for (final Question question in questions) question.withTranslation(null),
    ];
    if (_language == QuestionLanguage.english) {
      return original;
    }
    try {
      return await _repository
          .translateQuestions(original)
          .timeout(prepareTimeout);
    } catch (error) {
      debugPrint('Round starts in English: $error');
      return original;
    }
  }

  Future<void> _save(QuestionLanguage language) async {
    _language = language;
    notifyListeners();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(StorageKeys.questionLanguage, language.name);
  }
}
