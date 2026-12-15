import '../../core/services/translator_service.dart';
import '../models/question_model.dart';

/// Arabic versions of the questions. Every translated text is kept in memory,
/// so playing the same questions again is instant.
class TranslationRepository {
  TranslationRepository({required this._translator});

  final TranslatorService _translator;

  // ML Kit gets these two wrong without a sentence around them
  final Map<String, String> _translations = {'True': 'صح', 'False': 'خطأ'};

  static final RegExp _latinLetters = RegExp('[A-Za-z]');

  Future<bool> isModelReady() => _translator.isModelReady();

  Future<void> downloadModel() => _translator.downloadModel();

  /// Questions already written in Arabic are returned unchanged.
  Future<List<Question>> translateQuestions(List<Question> questions) {
    return Future.wait([
      for (final Question question in questions)
        if (question.isWrittenInArabic)
          Future.value(question)
        else
          _toArabic(question),
    ]);
  }

  Future<Question> _toArabic(Question question) async {
    final List<String> texts = await Future.wait(
      [question.question, ...question.options].map(_translate),
    );
    final List<String> options = texts.sublist(1);

    // Two answers can end up with the same Arabic word, the player could not
    // tell them apart
    final bool distinct = options.toSet().length == options.length;
    return question.withTranslation((
      question: texts.first,
      options: distinct ? options : question.options,
    ));
  }

  Future<String> _translate(String text) async {
    // Years, numbers and Arabic options stay as they are
    if (!_latinLetters.hasMatch(text)) {
      return text;
    }
    return _translations[text] ??= await _translator.translate(text);
  }
}
