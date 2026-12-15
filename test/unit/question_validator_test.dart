import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/validators/question_validator.dart';
import 'package:quizrena/data/models/question_pack.dart';

PackQuestion question(int n) => PackQuestion(
  text: 'Question $n',
  options: const ['A', 'B', 'C', 'D'],
  correctIndex: 0,
);

void main() {
  group('validateQuestion', () {
    const options = ['Cairo', 'Giza', 'Luxor', 'Aswan'];

    test('a complete question is valid', () {
      expect(
        QuestionValidator.validateQuestion(
          text: 'Capital of Egypt?',
          options: options,
          correctIndex: 0,
        ),
        isNull,
      );
    });

    test('empty text is rejected', () {
      expect(
        QuestionValidator.validateQuestion(
          text: '   ',
          options: options,
          correctIndex: 0,
        ),
        'Please enter the question text',
      );
    });

    test('an empty option is rejected', () {
      expect(
        QuestionValidator.validateQuestion(
          text: 'Q?',
          options: ['Cairo', 'Giza', ' ', 'Aswan'],
          correctIndex: 0,
        ),
        'All 4 options must be filled in',
      );
    });

    test('duplicate options are rejected, ignoring case and spaces', () {
      expect(
        QuestionValidator.validateQuestion(
          text: 'Q?',
          options: ['Cairo', ' cairo ', 'Luxor', 'Aswan'],
          correctIndex: 0,
        ),
        'The 4 options must all be different',
      );
    });

    test('fewer than four options are rejected', () {
      expect(
        QuestionValidator.validateQuestion(
          text: 'Q?',
          options: ['Cairo', 'Giza', 'Luxor'],
          correctIndex: 0,
        ),
        'A question needs exactly 4 options',
      );
    });

    test('no correct answer marked is rejected', () {
      expect(
        QuestionValidator.validateQuestion(
          text: 'Q?',
          options: options,
          correctIndex: null,
        ),
        'Mark exactly one option as correct',
      );
    });
  });

  group('validatePackName', () {
    test('a name is required', () {
      expect(QuestionValidator.validatePackName(null), isNotNull);
      expect(QuestionValidator.validatePackName('  '), isNotNull);
      expect(QuestionValidator.validatePackName('Egypt trivia'), isNull);
    });
  });

  group('validatePlayable', () {
    test('four questions are not enough', () {
      expect(
        QuestionValidator.validatePlayable([
          for (var i = 0; i < 4; i++) question(i),
        ]),
        'A pack needs at least 5 questions to be played (it has 4)',
      );
    });

    test('five questions can be played', () {
      expect(
        QuestionValidator.validatePlayable([
          for (var i = 0; i < 5; i++) question(i),
        ]),
        isNull,
      );
    });
  });
}
