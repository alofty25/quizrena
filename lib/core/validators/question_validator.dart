import 'package:quizrena/data/models/question_pack.dart';

class QuestionValidator {
  static const int optionCount = 4;
  static const int minQuestionsToPlay = 5;

  /// Returns the first rule the question breaks, or null if it is valid.
  static String? validateQuestion({
    required String text,
    required List<String> options,
    required int? correctIndex,
  }) {
    if (text.trim().isEmpty) {
      return 'Please enter the question text';
    }

    if (options.length != optionCount) {
      return 'A question needs exactly $optionCount options';
    }

    if (options.any((option) => option.trim().isEmpty)) {
      return 'All $optionCount options must be filled in';
    }

    // Trimmed and not case-sensitive: "Cairo" and " cairo " are the same
    final distinct = options.map((o) => o.trim().toLowerCase()).toSet();
    if (distinct.length != options.length) {
      return 'The $optionCount options must all be different';
    }

    if (correctIndex == null ||
        correctIndex < 0 ||
        correctIndex >= options.length) {
      return 'Mark exactly one option as correct';
    }

    return null;
  }

  static String? validatePackName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter a pack name';
    }
    return null;
  }

  /// A pack can only be played with at least [minQuestionsToPlay] questions.
  static String? validatePlayable(List<PackQuestion> questions) {
    if (questions.length < minQuestionsToPlay) {
      return 'A pack needs at least $minQuestionsToPlay questions to be '
          'played (it has ${questions.length})';
    }
    return null;
  }
}
