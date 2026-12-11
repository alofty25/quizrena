/// Text-to-speech service interface so question reading can be mocked in tests
/// and swapped without changing UI or viewmodel code.
abstract class TtsService {
  /// Speaks [text] aloud, replacing any currently playing utterance.
  Future<void> speak(String text);

  /// Immediately stops any in-progress speech.
  Future<void> stop();

  /// Releases resources held by the underlying TTS implementation.
  Future<void> dispose();
}

/// Formats a trivia question and its ordered answer options into a single
/// natural-sounding spoken prompt: `"<question> A: … B: … C: … D: …"`.
class QuestionSpeechFormatter {
  QuestionSpeechFormatter._();

  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _terminalPunctuation = RegExp(r'[.?!]$');

  /// Builds the spoken script for [question] followed by [options] in their
  /// exact (stable shuffled) order, labelled `A`, `B`, `C`, `D`, ...
  static String format({
    required String question,
    required List<String> options,
  }) {
    final StringBuffer buffer = StringBuffer();
    final String normalizedQuestion = _normalizeSentence(question);
    if (normalizedQuestion.isNotEmpty) {
      buffer.write(normalizedQuestion);
    }

    final int firstLabel = 'A'.codeUnitAt(0);
    for (int i = 0; i < options.length; i++) {
      final String optionText = _normalizeSentence(options[i]);
      if (optionText.isEmpty) {
        continue;
      }
      if (buffer.isNotEmpty) {
        buffer.write(' ');
      }
      final String label = String.fromCharCode(firstLabel + i);
      buffer.write('$label: $optionText');
    }

    return buffer.toString();
  }

  static String _normalizeSentence(String raw) {
    final String collapsed = raw.replaceAll(_whitespacePattern, ' ').trim();
    if (collapsed.isEmpty) {
      return '';
    }
    if (_terminalPunctuation.hasMatch(collapsed)) {
      return collapsed;
    }
    return '$collapsed.';
  }
}

