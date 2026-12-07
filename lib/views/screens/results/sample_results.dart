import 'dart:convert';

import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';

// Placeholder data until GameViewModel feeds the results screen.

const List<(String, String, List<String>)> _questions = [
  (
    'Which planet in the solar system has the most confirmed moons?',
    'Saturn',
    ['Jupiter', 'Uranus', 'Neptune'],
  ),
  ('What is the chemical symbol for gold?', 'Au', ['Ag', 'Gd', 'Go']),
  (
    'Who painted the ceiling of the Sistine Chapel?',
    'Michelangelo',
    ['Raphael', 'Leonardo da Vinci', 'Donatello'],
  ),
  ('The Great Wall of China is visible from the Moon.', 'False', ['True']),
  (
    'In which year did the first person walk on the Moon?',
    '1969',
    ['1965', '1972', '1959'],
  ),
  (
    'Which programming language is Flutter written in?',
    'Dart',
    ['Kotlin', 'Swift', 'JavaScript'],
  ),
  (
    'What is the longest river in Africa?',
    'Nile',
    ['Congo', 'Niger', 'Zambezi'],
  ),
  (
    'How many players are on the field for one football team?',
    '11',
    ['10', '9', '12'],
  ),
];

Question _question(int index) {
  final (text, correct, incorrect) = _questions[index % _questions.length];
  return Question.fromMap({
    'id': 'sample-$index',
    'category': 'General Knowledge',
    'type': incorrect.length == 1 ? 'boolean' : 'multiple',
    'difficulty': 'medium',
    'question': text,
    'correct_answer': correct,
    'incorrect_answers': jsonEncode(incorrect),
    'options': jsonEncode([correct, ...incorrect]),
  });
}

List<MatchAnswerRecord> buildSampleRecords([int count = 10]) {
  return List.generate(count, (i) {
    final question = _question(i);
    final skipped = i % 7 == 4;
    final timedOut = i % 9 == 6;
    final wrong = i % 4 == 2;
    final correct = !skipped && !timedOut && !wrong;
    final time = timedOut ? 20 : 3 + (i * 7) % 15;

    return MatchAnswerRecord(
      questionId: question.id,
      question: question,
      questionNumber: i + 1,
      chosenAnswer: skipped || timedOut
          ? null
          : correct
          ? question.correctAnswer
          : question.incorrectAnswers.first,
      isCorrect: correct,
      timeTakenSeconds: time,
      pointsEarned: correct ? 100 + (20 - time) * 5 : 0,
      wasSkipped: skipped,
    );
  });
}

int sampleScore(List<MatchAnswerRecord> records) =>
    records.fold(0, (sum, r) => sum + r.pointsEarned);

int sampleTotalTime(List<MatchAnswerRecord> records) =>
    records.fold(0, (sum, r) => sum + r.timeTakenSeconds);

const List<PlayerScore> samplePlayers = [
  (name: 'Karim', score: 3120),
  (name: 'Laila', score: 4510),
  (name: 'Youssef', score: 2280),
  (name: 'Nour', score: 3905),
];
