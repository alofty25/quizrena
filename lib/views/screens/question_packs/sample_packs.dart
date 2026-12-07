import 'package:quizrena/data/models/question_pack.dart';

// Placeholder packs until packs are stored in SQLite and Firestore.

const List<QuestionPack> sampleMyPacks = [
  QuestionPack(
    id: 'my-space',
    name: 'Space facts',
    questions: [
      PackQuestion(
        text: 'Which planet has the most confirmed moons?',
        options: ['Jupiter', 'Saturn', 'Uranus', 'Neptune'],
        correctIndex: 1,
      ),
      PackQuestion(
        text: 'What is the closest star to Earth?',
        options: ['Sirius', 'Proxima Centauri', 'The Sun', 'Vega'],
        correctIndex: 2,
      ),
      PackQuestion(
        text: 'How long does light from the Sun take to reach Earth?',
        options: ['8 seconds', '8 minutes', '8 hours', '8 days'],
        correctIndex: 1,
      ),
    ],
  ),
  QuestionPack(
    id: 'my-flutter',
    name: 'Flutter basics',
    questions: [
      PackQuestion(
        text: 'Which language is Flutter written in?',
        options: ['Kotlin', 'Swift', 'Dart', 'JavaScript'],
        correctIndex: 2,
      ),
      PackQuestion(
        text: 'Which widget rebuilds when its state changes?',
        options: ['StatelessWidget', 'StatefulWidget', 'Container', 'Text'],
        correctIndex: 1,
      ),
    ],
  ),
  QuestionPack(id: 'my-empty', name: 'Movie night', questions: []),
];

const List<QuestionPack> sampleSharedPacks = [
  QuestionPack(
    id: 'shared-history',
    name: 'Ancient Egypt',
    author: 'Nour',
    questions: [
      PackQuestion(
        text: 'Who was the last active pharaoh of ancient Egypt?',
        options: ['Ramses II', 'Cleopatra VII', 'Tutankhamun', 'Khufu'],
        correctIndex: 1,
      ),
      PackQuestion(
        text: 'Which river was the lifeline of ancient Egypt?',
        options: ['Tigris', 'Euphrates', 'Nile', 'Jordan'],
        correctIndex: 2,
      ),
    ],
  ),
  QuestionPack(
    id: 'shared-football',
    name: 'World Cup legends',
    author: 'Karim',
    questions: [
      PackQuestion(
        text: 'Which country has won the most World Cups?',
        options: ['Germany', 'Italy', 'Argentina', 'Brazil'],
        correctIndex: 3,
      ),
    ],
  ),
  QuestionPack(
    id: 'shared-music',
    name: 'Music through the decades',
    author: 'Laila',
    questions: [
      PackQuestion(
        text: 'Which band released "Abbey Road"?',
        options: ['The Rolling Stones', 'Queen', 'The Beatles', 'ABBA'],
        correctIndex: 2,
      ),
      PackQuestion(
        text: 'How many strings does a standard guitar have?',
        options: ['4', '5', '6', '7'],
        correctIndex: 2,
      ),
    ],
  ),
];
