import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/repositories/translation_repository.dart';
import 'package:quizrena/data/sample_data/sample_questions.dart';

import '../helpers/fake_translator.dart';

Question _question({
  String text = 'Capital of Egypt?',
  List<String> options = const ['Cairo', 'Giza', 'Luxor', 'Aswan'],
}) {
  return buildInlineQuestion(
    questionText: text,
    options: options,
    correctIndex: 0,
  );
}

void main() {
  late FakeTranslator translator;
  late TranslationRepository repository;

  setUp(() {
    translator = FakeTranslator();
    repository = TranslationRepository(translator: translator);
  });

  Future<Question> translate(Question question) async {
    return (await repository.translateQuestions([question])).single;
  }

  test('translates the text and the options in the same order', () async {
    final Question result = await translate(_question());

    expect(result.displayQuestion, 'ع Capital of Egypt?');
    expect(result.options.map(result.displayOption), [
      'ع Cairo',
      'ع Giza',
      'ع Luxor',
      'ع Aswan',
    ]);
    expect(result.isShownInArabic, isTrue);
  });

  test('the original English text is kept for checking answers', () async {
    final Question result = await translate(_question());

    expect(result.question, 'Capital of Egypt?');
    expect(result.correctAnswer, 'Cairo');
    expect(result.options, ['Cairo', 'Giza', 'Luxor', 'Aswan']);
  });

  test('a replayed question is not translated again', () async {
    await translate(_question());
    final int calls = translator.translated.length;

    final Question again = await translate(_question());

    expect(again.displayOption('Giza'), 'ع Giza');
    expect(translator.translated, hasLength(calls));
  });

  test('a question written in Arabic is skipped', () async {
    final Question result = await translate(_question(text: 'ما عاصمة مصر؟'));

    expect(translator.translated, isEmpty);
    expect(result.translation, isNull);
    expect(result.displayQuestion, 'ما عاصمة مصر؟');
    expect(result.isShownInArabic, isTrue);
  });

  test('numbers are not sent to the translator', () async {
    final Question result = await translate(
      _question(text: 'First Moon walk?', options: ['1969', '1965', '1972']),
    );

    expect(translator.translated, ['First Moon walk?']);
    expect(result.displayOption('1969'), '1969');
  });

  test('True and False have fixed translations', () async {
    final Question result = await translate(
      _question(text: 'Is Cairo big?', options: ['True', 'False']),
    );

    expect(result.displayOption('True'), 'صح');
    expect(result.displayOption('False'), 'خطأ');
  });

  test('options stay in English when two get the same translation', () async {
    translator.answers.addAll({'Giza': 'الجيزة', 'Luxor': 'الجيزة'});

    final Question result = await translate(_question());

    expect(result.displayQuestion, 'ع Capital of Egypt?');
    expect(result.displayOption('Giza'), 'Giza');
    expect(result.displayOption('Luxor'), 'Luxor');
  });
}
