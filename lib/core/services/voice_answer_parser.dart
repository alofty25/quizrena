import 'dart:math';

import 'package:flutter/foundation.dart';

/// How a spoken transcript matched an answer option.
enum VoiceMatchKind {
  /// Matched an option label (`"A"`, `"option B"`, `"letter C"`, etc.).
  letter,

  /// Matched an option's normalized text verbatim.
  exactText,

  /// Matched an option's text via phrase containment or edit similarity.
  fuzzyText,
}

/// Result returned by [VoiceAnswerParser] when a spoken phrase maps cleanly
/// to one of the active answer options.
@immutable
class VoiceAnswerMatch {
  const VoiceAnswerMatch({
    required this.index,
    required this.optionText,
    required this.kind,
    required this.confidence,
  });

  /// Zero-based index into the question's ordered options list.
  final int index;

  /// Original display text of the matched option.
  final String optionText;

  /// Strategy that produced the match.
  final VoiceMatchKind kind;

  /// Match confidence in `(0.0, 1.0]`.
  final double confidence;
}

/// Maps speech-to-text transcripts (such as `"A"`, `"option B"`, `"Saturn"`,
/// or close phonetic/spelling variants) to an active option index.
class VoiceAnswerParser {
  VoiceAnswerParser._();

  static final RegExp _punctuationPattern = RegExp(
    r'''[^\p{L}\p{N}\s]''',
    unicode: true,
  );
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _explicitLabelPattern = RegExp(
    r'\b(?:option|letter|choice|answer)\s+([a-z]+)\b',
  );
  static final RegExp _multiLabelChoicePattern = RegExp(
    r'\b(?:option|letter|choice|answer)?\s*([a-d])\s+(?:or|and|versus|vs)\s+(?:option|letter|choice|answer)?\s*([a-d])\b',
  );

  static const Map<String, int> _letterTokens = <String, int>{
    'a': 0,
    'ay': 0,
    'eh': 0,
    'b': 1,
    'bee': 1,
    'be': 1,
    'c': 2,
    'see': 2,
    'sea': 2,
    'd': 3,
    'dee': 3,
  };

  static const List<String> _leadingFillers = <String>[
    'my final answer is',
    'the final answer is',
    'my answer is',
    'the answer is',
    'answer is',
    'i will go with',
    'ill go with',
    'i choose',
    'i pick',
    'i think it is',
    'i think its',
    'i think',
    'i guess',
    'go with',
    'final answer',
    'select',
    'choose',
    'pick',
    'answer',
    'it is',
    'its',
    'maybe',
    'probably',
    'is it',
  ];

  static const List<String> _trailingFillers = <String>[
    'please',
    'final answer',
    'i think',
    'maybe',
  ];

  static const Map<String, String> _numberWords = <String, String>{
    'zero': '0',
    'one': '1',
    'two': '2',
    'three': '3',
    'four': '4',
    'five': '5',
    'six': '6',
    'seven': '7',
    'eight': '8',
    'nine': '9',
    'ten': '10',
  };

  static const Set<String> _articles = <String>{'the', 'a', 'an'};

  /// Attempts to match [transcript] against [options] in their stable order,
  /// ignoring any option indices in [eliminatedIndices].
  ///
  /// Returns `null` when nothing matches confidently or when the transcript is
  /// ambiguous.
  static VoiceAnswerMatch? parse(
    String transcript,
    List<String> options, {
    Set<int> eliminatedIndices = const <int>{},
  }) {
    if (options.isEmpty) {
      return null;
    }

    final String cleaned = _normalize(transcript);
    if (cleaned.isEmpty) {
      return null;
    }

    final String stripped = _stripFillers(cleaned);
    final List<String> normalizedOptions = <String>[
      for (final String option in options) _normalize(option),
    ];

    // 1. Exact text match first so an option literally named "A", "Be", or
    // "Sea" matches by text before letter homophone rules run.
    final int? exactIndex = _findExactMatch(<String>[
      cleaned,
      if (stripped.isNotEmpty) stripped,
    ], normalizedOptions);
    if (exactIndex != null) {
      if (eliminatedIndices.contains(exactIndex)) {
        return null;
      }
      return VoiceAnswerMatch(
        index: exactIndex,
        optionText: options[exactIndex],
        kind: VoiceMatchKind.exactText,
        confidence: 1.0,
      );
    }

    // Reject obvious multi-choice ambiguity like "A or B" / "option C or D".
    final RegExpMatch? multiMatch = _multiLabelChoicePattern.firstMatch(
      cleaned,
    );
    if (multiMatch != null && multiMatch.group(1) != multiMatch.group(2)) {
      return null;
    }

    // 2. Explicit option/letter phrasing: "option B", "letter C", "choice A".
    final int? explicitLetterIndex = _parseExplicitLetter(
      cleaned,
      options.length,
    );
    if (explicitLetterIndex != null) {
      if (eliminatedIndices.contains(explicitLetterIndex)) {
        return null;
      }
      return VoiceAnswerMatch(
        index: explicitLetterIndex,
        optionText: options[explicitLetterIndex],
        kind: VoiceMatchKind.letter,
        confidence: 1.0,
      );
    }

    // 3. Standalone letter or letter homophone (after stripping fillers).
    final int? standaloneLetterIndex = _parseStandaloneLetter(
      stripped,
      options.length,
    );
    if (standaloneLetterIndex != null) {
      if (eliminatedIndices.contains(standaloneLetterIndex)) {
        return null;
      }
      return VoiceAnswerMatch(
        index: standaloneLetterIndex,
        optionText: options[standaloneLetterIndex],
        kind: VoiceMatchKind.letter,
        confidence: 0.95,
      );
    }

    // 4. Close / fuzzy match against the option text.
    return _findFuzzyMatch(
      cleaned: cleaned,
      stripped: stripped,
      options: options,
      normalizedOptions: normalizedOptions,
      eliminatedIndices: eliminatedIndices,
    );
  }

  /// Evaluates [transcripts] in priority order (primary transcript followed by
  /// recognizer alternates) and returns the best match, or `null` if none match.
  static VoiceAnswerMatch? parseWithAlternates(
    List<String> transcripts,
    List<String> options, {
    Set<int> eliminatedIndices = const <int>{},
  }) {
    VoiceAnswerMatch? best;
    for (int i = 0; i < transcripts.length; i++) {
      final VoiceAnswerMatch? candidate = parse(
        transcripts[i],
        options,
        eliminatedIndices: eliminatedIndices,
      );
      if (candidate == null) {
        continue;
      }
      if (i == 0 && candidate.confidence >= 0.95) {
        return candidate;
      }
      if (best == null || candidate.confidence > best.confidence) {
        best = candidate;
      }
    }
    return best;
  }

  static int? _findExactMatch(
    List<String> candidates,
    List<String> normalizedOptions,
  ) {
    for (final String candidate in candidates) {
      final String candidateNoArticle = _stripLeadingArticle(candidate);
      final String candidateDigit = _numberWords[candidate] ?? candidate;
      for (int i = 0; i < normalizedOptions.length; i++) {
        final String option = normalizedOptions[i];
        if (option.isEmpty) {
          continue;
        }
        final String optionNoArticle = _stripLeadingArticle(option);
        if (candidate == option ||
            candidateDigit == option ||
            (candidateNoArticle.isNotEmpty &&
                candidateNoArticle == optionNoArticle)) {
          return i;
        }
      }
    }
    return null;
  }

  static int? _parseExplicitLetter(String cleaned, int optionCount) {
    final List<RegExpMatch> matches = _explicitLabelPattern
        .allMatches(cleaned)
        .toList();
    if (matches.isEmpty) {
      return null;
    }

    final Set<int> foundIndices = <int>{};
    for (final RegExpMatch match in matches) {
      final String? token = match.group(1);
      if (token == null) {
        continue;
      }
      final int? index = _letterTokens[token];
      if (index != null && index < optionCount) {
        foundIndices.add(index);
      }
    }
    return foundIndices.length == 1 ? foundIndices.first : null;
  }

  static int? _parseStandaloneLetter(String stripped, int optionCount) {
    if (stripped.isEmpty) {
      return null;
    }
    final int? index = _letterTokens[stripped];
    if (index != null && index < optionCount) {
      return index;
    }
    return null;
  }

  static VoiceAnswerMatch? _findFuzzyMatch({
    required String cleaned,
    required String stripped,
    required List<String> options,
    required List<String> normalizedOptions,
    required Set<int> eliminatedIndices,
  }) {
    final String query = stripped.isNotEmpty ? stripped : cleaned;
    final String queryNoArticle = _stripLeadingArticle(query);

    // 4a. Unambiguous whole-phrase containment (e.g., "i think saturn is right"
    // contains "saturn").
    final List<int> phraseMatches = <int>[];
    for (int i = 0; i < normalizedOptions.length; i++) {
      final String option = normalizedOptions[i];
      if (option.length < 3) {
        continue;
      }
      if (_containsWholePhrase(cleaned, option) ||
          _containsWholePhrase(query, option)) {
        phraseMatches.add(i);
      }
    }
    if (phraseMatches.length == 1) {
      final int matched = phraseMatches.first;
      if (eliminatedIndices.contains(matched)) {
        return null;
      }
      return VoiceAnswerMatch(
        index: matched,
        optionText: options[matched],
        kind: VoiceMatchKind.fuzzyText,
        confidence: 0.9,
      );
    }

    // 4b. Unambiguous significant-token match (e.g., "Einstein" for "Albert Einstein").
    final List<String> queryTokens = _significantTokens(queryNoArticle);
    if (queryTokens.isNotEmpty) {
      final List<int> tokenMatchedIndices = <int>[];
      for (int i = 0; i < normalizedOptions.length; i++) {
        final List<String> optTokens = _significantTokens(
          _stripLeadingArticle(normalizedOptions[i]),
        );
        if (optTokens.isEmpty) {
          continue;
        }
        final bool allQueryTokensPresent = queryTokens.every(
          (String t) => t.length >= 4 && optTokens.contains(t),
        );
        if (allQueryTokensPresent) {
          tokenMatchedIndices.add(i);
        }
      }
      if (tokenMatchedIndices.length == 1) {
        final int matched = tokenMatchedIndices.first;
        if (eliminatedIndices.contains(matched)) {
          return null;
        }
        return VoiceAnswerMatch(
          index: matched,
          optionText: options[matched],
          kind: VoiceMatchKind.fuzzyText,
          confidence: 0.85,
        );
      }
    }

    // 4c. Levenshtein edit-distance similarity against every option.
    int? bestIndex;
    double bestScore = 0.0;
    double secondBestScore = 0.0;

    for (int i = 0; i < normalizedOptions.length; i++) {
      final String option = normalizedOptions[i];
      if (option.length < 3 || queryNoArticle.length < 3) {
        continue;
      }
      final String optionNoArticle = _stripLeadingArticle(option);
      final double charScore = max(
        _similarity(query, option),
        _similarity(queryNoArticle, optionNoArticle),
      );
      final double phoneticScore =
          _phoneticSimilarity(queryNoArticle, optionNoArticle) * 0.9;
      final double score = max(charScore, phoneticScore);
      if (score > bestScore) {
        secondBestScore = bestScore;
        bestScore = score;
        bestIndex = i;
      } else if (score > secondBestScore) {
        secondBestScore = score;
      }
    }

    if (bestIndex == null) {
      return null;
    }

    final int maxLen = max(
      normalizedOptions[bestIndex].length,
      queryNoArticle.length,
    );
    final double threshold = maxLen <= 4 ? 0.75 : 0.65;
    final bool clearMargin = (bestScore - secondBestScore) >= 0.12;

    if (bestScore >= threshold && clearMargin) {
      if (eliminatedIndices.contains(bestIndex)) {
        return null;
      }
      return VoiceAnswerMatch(
        index: bestIndex,
        optionText: options[bestIndex],
        kind: VoiceMatchKind.fuzzyText,
        confidence: bestScore,
      );
    }

    return null;
  }

  static String _normalize(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(_punctuationPattern, ' ')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
  }

  static String _stripFillers(String cleaned) {
    String current = cleaned;
    bool changed = true;
    while (changed) {
      changed = false;
      for (final String filler in _leadingFillers) {
        if (current == filler) {
          return '';
        }
        if (current.startsWith('$filler ')) {
          current = current.substring(filler.length + 1).trim();
          changed = true;
          break;
        }
      }
    }

    changed = true;
    while (changed) {
      changed = false;
      for (final String filler in _trailingFillers) {
        if (current.endsWith(' $filler')) {
          current = current
              .substring(0, current.length - filler.length - 1)
              .trim();
          changed = true;
          break;
        }
      }
    }
    return current;
  }

  static String _stripLeadingArticle(String text) {
    for (final String article in _articles) {
      if (text.startsWith('$article ')) {
        return text.substring(article.length + 1).trim();
      }
    }
    return text;
  }

  static bool _containsWholePhrase(String haystack, String needle) {
    final String escaped = RegExp.escape(needle);
    return RegExp('(?:^|\\s)$escaped(?:\\s|\$)').hasMatch(haystack);
  }

  static List<String> _significantTokens(String text) {
    return text
        .split(' ')
        .where((String t) => t.isNotEmpty && !_articles.contains(t))
        .toList(growable: false);
  }

  static double _phoneticSimilarity(String a, String b) {
    if (a.length < 4 || b.length < 4) {
      return 0.0;
    }
    final String pa = _phoneticNormalize(a);
    final String pb = _phoneticNormalize(b);
    return _similarity(pa, pb);
  }

  static String _phoneticNormalize(String input) {
    String s = input
        .replaceAll('ph', 'f')
        .replaceAll('ck', 'k')
        .replaceAll('qu', 'kw')
        .replaceAll('oo', 'u')
        .replaceAll('ee', 'i')
        .replaceAll('ea', 'i')
        .replaceAll('c', 'k')
        .replaceAll(RegExp(r'(.)\1+'), r'$1');
    if (s.length >= 5 && s.endsWith('e')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  static double _similarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) {
      return 0.0;
    }
    if (a == b) {
      return 1.0;
    }
    final int distance = _levenshtein(a, b);
    final int maxLength = max(a.length, b.length);
    return 1.0 - (distance / maxLength);
  }

  static int _levenshtein(String a, String b) {
    final int m = a.length;
    final int n = b.length;
    List<int> prev = List<int>.generate(n + 1, (int j) => j);
    List<int> curr = List<int>.filled(n + 1, 0);

    for (int i = 1; i <= m; i++) {
      curr[0] = i;
      final int aCode = a.codeUnitAt(i - 1);
      for (int j = 1; j <= n; j++) {
        final int cost = aCode == b.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = min(min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      final List<int> tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[n];
  }
}
