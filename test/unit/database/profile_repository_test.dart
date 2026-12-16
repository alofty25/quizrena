import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/datasources/firebase/profile_remote_data_source.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:quizrena/data/models/match_answer_record.dart';

int at(int day, int hour) =>
    DateTime(2026, 12, day, hour).millisecondsSinceEpoch;

Map<String, Object?> match(
  String id, {
  int? categoryId,
  String status = 'finished',
  int? finishedAt,
}) {
  return <String, Object?>{
    'id': id,
    'mode': 'solo',
    'category_id': categoryId,
    'question_count': 10,
    'status': status,
    'started_at': 1000,
    'finished_at': finishedAt,
  };
}

Map<String, Object?> participant(
  String id,
  String matchId, {
  int score = 0,
  int correctCount = 0,
}) {
  return <String, Object?>{
    'id': id,
    'match_id': matchId,
    'seat': 1,
    'display_name': 'Player 1',
    'score': score,
    'correct_count': correctCount,
  };
}

Map<String, Object?> question(String id, int categoryId) {
  return <String, Object?>{
    'id': id,
    'type': 'multiple',
    'category_id': categoryId,
    'difficulty': 'easy',
    'question': 'Question $id',
    'correct_answer': 'a',
    'incorrect_answers': '["b","c","d"]',
  };
}

Map<String, Object?> answer(
  String id,
  String participantId,
  int number,
  String questionId, {
  required bool correct,
}) {
  return <String, Object?>{
    'id': id,
    'participant_id': participantId,
    'question_number': number,
    'cached_question_id': questionId,
    'is_correct': correct ? 1 : 0,
    'time_taken_ms': 1000,
  };
}

void main() {
  late AppDatabase database;
  late ProfileRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repository = ProfileRepository(
      database: database,
      remote: FirestoreDataSource(FakeFirebaseFirestore()),
    );
    await database.categories.upsertAll(<Map<String, Object?>>[
      <String, Object?>{'id': 9, 'name': 'General', 'last_updated': 1},
      <String, Object?>{'id': 17, 'name': 'Science', 'last_updated': 1},
    ]);
    await database.cachedQuestions.insertAll(<Map<String, Object?>>[
      question('q1', 9),
      question('q2', 9),
      question('q3', 17),
    ]);
  });

  tearDown(() => database.close());

  test('category accuracy becomes CategoryAccuracy with a percent', () async {
    await database.matches.insert(match('m1', finishedAt: at(10, 9)));
    await database.participants.insertAll(<Map<String, Object?>>[
      participant('p1', 'm1'),
    ]);
    await database.answers.insertAll(<Map<String, Object?>>[
      answer('a1', 'p1', 1, 'q1', correct: true),
      answer('a2', 'p1', 2, 'q2', correct: false),
      answer('a3', 'p1', 3, 'q3', correct: true),
    ]);

    final List<CategoryAccuracy> result = await repository
        .getCategoryAccuracy();

    expect(result.map((item) => item.category), <String>['General', 'Science']);
    expect(result.first.percent, 50);
    expect(result.last.percent, 100);
  });

  test('recent accuracy is oldest first for the chart', () async {
    await database.matches.insert(match('m1', finishedAt: at(10, 9)));
    await database.matches.insert(match('m2', finishedAt: at(11, 9)));
    await database.participants.insertAll(<Map<String, Object?>>[
      participant('p1', 'm1', correctCount: 6),
      participant('p2', 'm2', correctCount: 8),
    ]);

    final List<AccuracyPoint> result = await repository.getRecentAccuracy();

    expect(result.map((point) => point.percent), <int>[60, 80]);
    expect(result.first.finishedAt, DateTime(2026, 12, 10, 9));
  });

  test('history becomes MatchSummary, newest first, with a title', () async {
    await database.matches.insert(
      match('m1', categoryId: 9, finishedAt: at(10, 9)),
    );
    await database.matches.insert(match('m2', finishedAt: at(11, 9)));
    await database.participants.insertAll(<Map<String, Object?>>[
      participant('p1', 'm1', score: 70, correctCount: 7),
      participant('p2', 'm2', score: 40, correctCount: 4),
    ]);

    final List<MatchSummary> result = await repository.getHistory();

    expect(result.map((match) => match.matchId), <String>['m2', 'm1']);
    expect(result.map((match) => match.title), <String>[
      'Solo',
      'Solo · General',
    ]);
    expect(result.last.score, 70);
    expect(result.last.correctCount, 7);
    expect(result.last.questionCount, 10);
  });

  test('no matches gives three empty lists', () async {
    expect(await repository.getCategoryAccuracy(), isEmpty);
    expect(await repository.getRecentAccuracy(), isEmpty);
    expect(await repository.getHistory(), isEmpty);
  });
  test('review rebuilds the answers of one match in order', () async {
    await database.matches.insert(match('m1', finishedAt: at(10, 9)));
    await database.participants.insertAll(<Map<String, Object?>>[
      participant('p1', 'm1'),
    ]);
    await database.answers.insertAll(<Map<String, Object?>>[
      answer('a2', 'p1', 2, 'q3', correct: false),
      answer('a1', 'p1', 1, 'q1', correct: true),
    ]);

    final List<MatchAnswerRecord> review = await repository.getReview('p1');

    expect(review.map((record) => record.questionNumber), <int>[1, 2]);
    expect(review.first.question.question, 'Question q1');
    expect(review.first.question.correctAnswer, 'a');
    expect(review.first.question.category, 'General');
    expect(review.first.isCorrect, isTrue);
    expect(review.last.question.category, 'Science');
    expect(review.last.isCorrect, isFalse);
    expect(review.last.timeTakenSeconds, 1);
  });

  test('review of an unknown participant is empty', () async {
    expect(await repository.getReview('nobody'), isEmpty);
  });
}
