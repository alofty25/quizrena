import 'dart:convert';
import 'dart:math';

import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/models/question_pack.dart';

/// Sample trivia bank used to populate matches until the OpenTDB / SQLite
/// trivia repository is wired in.
const List<
  (
    String category,
    String difficulty,
    String text,
    String correct,
    List<String> wrong,
  )
>
_sampleBank = [
  (
    'Science',
    'easy',
    'Which planet in the solar system has the most confirmed moons?',
    'Saturn',
    ['Jupiter', 'Uranus', 'Neptune'],
  ),
  (
    'Science',
    'easy',
    'What is the chemical symbol for gold?',
    'Au',
    ['Ag', 'Gd', 'Go'],
  ),
  (
    'Art',
    'medium',
    'Who painted the ceiling of the Sistine Chapel?',
    'Michelangelo',
    ['Raphael', 'Leonardo da Vinci', 'Donatello'],
  ),
  (
    'Geography',
    'easy',
    'The Great Wall of China is visible from the Moon with the naked eye.',
    'False',
    ['True'],
  ),
  (
    'History',
    'easy',
    'In which year did the first person walk on the Moon?',
    '1969',
    ['1965', '1972', '1959'],
  ),
  (
    'Technology',
    'easy',
    'Which programming language is Flutter written in?',
    'Dart',
    ['Kotlin', 'Swift', 'JavaScript'],
  ),
  (
    'Geography',
    'easy',
    'What is the longest river in Africa?',
    'Nile',
    ['Congo', 'Niger', 'Zambezi'],
  ),
  (
    'Sports',
    'easy',
    'How many players are on the field for one football team?',
    '11',
    ['10', '9', '12'],
  ),
  (
    'Science',
    'medium',
    'What is the hardest naturally occurring mineral on Earth?',
    'Diamond',
    ['Quartz', 'Topaz', 'Corundum'],
  ),
  (
    'Geography',
    'medium',
    'Which country has the most natural lakes in the world?',
    'Canada',
    ['Russia', 'Finland', 'Brazil'],
  ),
  (
    'History',
    'medium',
    'Which ancient civilization built the city of Petra?',
    'Nabataeans',
    ['Romans', 'Phoenicians', 'Babylonians'],
  ),
  (
    'Technology',
    'medium',
    'What does HTTP stand for?',
    'HyperText Transfer Protocol',
    [
      'High Transfer Text Process',
      'Hyperlink Transmission Terminal Protocol',
      'Host Text Transport Path',
    ],
  ),
  (
    'Science',
    'hard',
    'Which element has the atomic number 79?',
    'Gold',
    ['Silver', 'Platinum', 'Mercury'],
  ),
  (
    'General Knowledge',
    'medium',
    'Which instrument has 88 keys on a standard modern version?',
    'Piano',
    ['Harpsichord', 'Accordion', 'Pipe organ'],
  ),
  (
    'General Knowledge',
    'hard',
    'Which language has the most native speakers in the world?',
    'Mandarin Chinese',
    ['Spanish', 'English', 'Hindi'],
  ),
];

/// Builds [count] playable [Question] instances for a game session.
///
/// Options are shuffled once per question via [Question.fromJson] so their
/// order stays stable across rebuilds and rotations.
List<Question> buildSampleQuestions({
  int count = 10,
  String? category,
  String? difficulty,
  Random? random,
}) {
  final int safeCount = count < 1 ? 1 : count;
  final Random rng = random ?? Random();

  return List<Question>.generate(safeCount, (int index) {
    final (
      String defaultCategory,
      String defaultDifficulty,
      String text,
      String correct,
      List<String> wrong,
    ) = _sampleBank[index % _sampleBank.length];

    final String effectiveCategory =
        (category == null || category.isEmpty || category == 'Any')
        ? defaultCategory
        : category;
    final String effectiveDifficulty =
        (difficulty == null || difficulty.isEmpty || difficulty == 'any')
        ? defaultDifficulty
        : difficulty;

    final String questionText = index < _sampleBank.length
        ? text
        : '$text (Round ${(index ~/ _sampleBank.length) + 1})';

    return Question.fromJson(<String, dynamic>{
      'category': effectiveCategory,
      'type': wrong.length == 1 ? 'boolean' : 'multiple',
      'difficulty': effectiveDifficulty,
      'question': questionText,
      'correct_answer': correct,
      'incorrect_answers': wrong,
    }, random: rng);
  });
}

/// Converts a custom [QuestionPack]'s questions into playable [Question]
/// models while preserving the author's exact option order.
List<Question> questionsFromPack(
  List<PackQuestion> packQuestions, {
  String packName = 'Custom Pack',
}) {
  final String category = packName.trim().isEmpty ? 'Custom Pack' : packName;
  return List<Question>.generate(packQuestions.length, (int index) {
    final PackQuestion item = packQuestions[index];
    final String correct = item.correctAnswer;
    final List<String> incorrect = <String>[
      for (int i = 0; i < item.options.length; i++)
        if (i != item.correctIndex) item.options[i],
    ];

    return Question.fromMap(<String, dynamic>{
      'id': 'pack-$index-${item.text.hashCode}',
      'category': category,
      'type': incorrect.length == 1 ? 'boolean' : 'multiple',
      'difficulty': 'medium',
      'question': item.text,
      'correct_answer': correct,
      'incorrect_answers': jsonEncode(incorrect),
      'options': jsonEncode(item.options),
    });
  });
}

/// Builds a single [Question] from raw text/options while preserving the given
/// [options] order (used when [QuestionScreen] is instantiated directly).
Question buildInlineQuestion({
  required String questionText,
  required List<String> options,
  required int correctIndex,
}) {
  final int safeIndex = correctIndex.clamp(0, options.length - 1);
  final String correct = options[safeIndex];
  final List<String> incorrect = <String>[
    for (int i = 0; i < options.length; i++)
      if (i != safeIndex) options[i],
  ];

  return Question.fromMap(<String, dynamic>{
    'id': 'inline-${questionText.hashCode}',
    'category': 'General Knowledge',
    'type': incorrect.length == 1 ? 'boolean' : 'multiple',
    'difficulty': 'medium',
    'question': questionText,
    'correct_answer': correct,
    'incorrect_answers': jsonEncode(incorrect),
    'options': jsonEncode(options),
  });
}
