import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/services/voice_answer_parser.dart';

void main() {
  const List<String> planets = <String>[
    'Jupiter',
    'Saturn',
    'Uranus',
    'Neptune',
  ];

  group('VoiceAnswerParser - letters and option labels', () {
    test('maps bare letters A, B, C, D case-insensitively', () {
      expect(VoiceAnswerParser.parse('A', planets)?.index, 0);
      expect(VoiceAnswerParser.parse('b', planets)?.index, 1);
      expect(VoiceAnswerParser.parse('C.', planets)?.index, 2);
      expect(VoiceAnswerParser.parse('  d  ', planets)?.index, 3);
      expect(
        VoiceAnswerParser.parse('A', planets)?.kind,
        VoiceMatchKind.letter,
      );
    });

    test('maps "option X", "letter X", "choice X", "answer X" phrasings', () {
      expect(VoiceAnswerParser.parse('option A', planets)?.index, 0);
      expect(VoiceAnswerParser.parse('Option B', planets)?.index, 1);
      expect(VoiceAnswerParser.parse('letter C', planets)?.index, 2);
      expect(VoiceAnswerParser.parse('choice D', planets)?.index, 3);
      expect(VoiceAnswerParser.parse('answer B', planets)?.index, 1);
      expect(VoiceAnswerParser.parse('I choose option C', planets)?.index, 2);
      expect(
        VoiceAnswerParser.parse('My final answer is letter D', planets)?.index,
        3,
      );
    });

    test('maps common speech recognizer letter homophones', () {
      expect(VoiceAnswerParser.parse('option bee', planets)?.index, 1);
      expect(VoiceAnswerParser.parse('option see', planets)?.index, 2);
      expect(VoiceAnswerParser.parse('option dee', planets)?.index, 3);
      expect(VoiceAnswerParser.parse('bee', planets)?.index, 1);
      expect(VoiceAnswerParser.parse('see', planets)?.index, 2);
      expect(VoiceAnswerParser.parse('dee', planets)?.index, 3);
      expect(VoiceAnswerParser.parse('my answer is b', planets)?.index, 1);
    });

    test('does not misread "a" inside an unrelated phrase as option A', () {
      expect(VoiceAnswerParser.parse('a random guess', planets), isNull);
      expect(VoiceAnswerParser.parse('take a break', planets), isNull);
    });

    test('rejects out-of-range letters on 2-option boolean questions', () {
      const List<String> boolOptions = <String>['True', 'False'];

      expect(VoiceAnswerParser.parse('A', boolOptions)?.index, 0);
      expect(VoiceAnswerParser.parse('option B', boolOptions)?.index, 1);
      expect(VoiceAnswerParser.parse('C', boolOptions), isNull);
      expect(VoiceAnswerParser.parse('option D', boolOptions), isNull);
    });
  });

  group('VoiceAnswerParser - answer text and close matches', () {
    test('maps exact option text and filler-wrapped option text', () {
      final VoiceAnswerMatch? direct = VoiceAnswerParser.parse(
        'Saturn',
        planets,
      );
      expect(direct?.index, 1);
      expect(direct?.optionText, 'Saturn');
      expect(direct?.kind, VoiceMatchKind.exactText);

      expect(
        VoiceAnswerParser.parse('The answer is Neptune', planets)?.index,
        3,
      );
      expect(
        VoiceAnswerParser.parse("I think it's Jupiter", planets)?.index,
        0,
      );
      expect(
        VoiceAnswerParser.parse('Go with Uranus please', planets)?.index,
        2,
      );
    });

    test(
      'prefers exact option text over letter homophones when option matches',
      () {
        const List<String> homophoneOptions = <String>[
          'Ant',
          'Bee',
          'Sea',
          'Dog',
        ];
        final VoiceAnswerMatch? bee = VoiceAnswerParser.parse(
          'Bee',
          homophoneOptions,
        );
        expect(bee?.index, 1);
        expect(bee?.kind, VoiceMatchKind.exactText);

        final VoiceAnswerMatch? sea = VoiceAnswerParser.parse(
          'Sea',
          homophoneOptions,
        );
        expect(sea?.index, 2);
        expect(sea?.kind, VoiceMatchKind.exactText);
      },
    );

    test('handles articles, number words, and multi-word partial tokens', () {
      const List<String> mixed = <String>[
        'Albert Einstein',
        'Isaac Newton',
        'The Nile',
        '4',
      ];

      expect(VoiceAnswerParser.parse('Einstein', mixed)?.index, 0);
      expect(VoiceAnswerParser.parse('Newton', mixed)?.index, 1);
      expect(VoiceAnswerParser.parse('Nile', mixed)?.index, 2);
      expect(VoiceAnswerParser.parse('four', mixed)?.index, 3);
    });

    test('maps close phonetic/spelling misrecognitions via fuzzy match', () {
      final VoiceAnswerMatch? typoSaturn = VoiceAnswerParser.parse(
        'satran',
        planets,
      );
      expect(typoSaturn?.index, 1);
      expect(typoSaturn?.kind, VoiceMatchKind.fuzzyText);

      expect(VoiceAnswerParser.parse('jupitor', planets)?.index, 0);
      expect(VoiceAnswerParser.parse('neptoon', planets)?.index, 3);
      expect(
        VoiceAnswerParser.parse('I think Saturn is right', planets)?.index,
        1,
      );
    });

    test('uses alternates when primary transcript does not match', () {
      final VoiceAnswerMatch? match = VoiceAnswerParser.parseWithAlternates(
        <String>['uh something', 'option B'],
        planets,
      );
      expect(match?.index, 1);
      expect(match?.kind, VoiceMatchKind.letter);
    });
  });

  group('VoiceAnswerParser - no match, ambiguity, and 50/50 elimination', () {
    test('returns null for empty, filler-only, or unrelated speech', () {
      expect(VoiceAnswerParser.parse('', planets), isNull);
      expect(VoiceAnswerParser.parse('   ', planets), isNull);
      expect(VoiceAnswerParser.parse('um uh', planets), isNull);
      expect(VoiceAnswerParser.parse("I don't know", planets), isNull);
      expect(VoiceAnswerParser.parse('banana smoothie', planets), isNull);
      expect(VoiceAnswerParser.parse('planet', planets), isNull);
    });

    test('returns null for ambiguous multi-option utterances', () {
      expect(VoiceAnswerParser.parse('A or B', planets), isNull);
      expect(VoiceAnswerParser.parse('maybe option C or D', planets), isNull);

      const List<String> sharedPrefix = <String>[
        'New York',
        'New Jersey',
        'Texas',
        'Florida',
      ];
      expect(VoiceAnswerParser.parse('New', sharedPrefix), isNull);
    });

    test('ignores options eliminated by 50/50', () {
      final Set<int> eliminated = <int>{0, 2}; // Jupiter and Uranus removed

      expect(
        VoiceAnswerParser.parse('A', planets, eliminatedIndices: eliminated),
        isNull,
      );
      expect(
        VoiceAnswerParser.parse(
          'option A',
          planets,
          eliminatedIndices: eliminated,
        ),
        isNull,
      );
      expect(
        VoiceAnswerParser.parse(
          'Jupiter',
          planets,
          eliminatedIndices: eliminated,
        ),
        isNull,
      );
      expect(
        VoiceAnswerParser.parse(
          'option B',
          planets,
          eliminatedIndices: eliminated,
        )?.index,
        1,
      );
    });
  });
}
