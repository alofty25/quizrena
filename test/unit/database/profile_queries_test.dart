import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
  int seat = 1,
  int score = 0,
  int correctCount = 0,
}) {
  return <String, Object?>{
    'id': id,
    'match_id': matchId,
    'seat': seat,
    'display_name': 'Player $seat',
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

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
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

  test("category accuracy counts only the owner's finished answers", () async {
    await database.matches.insert(match('m1', finishedAt: at(10, 9)));
    await database.participants.insertAll(<Map<String, Object?>>[
      participant('p1', 'm1'),
      participant('p1b', 'm1', seat: 2), // a friend: must not count
    ]);
    await database.answers.insertAll(<Map<String, Object?>>[
      answer('a1', 'p1', 1, 'q1', correct: true),
      answer('a2', 'p1', 2, 'q2', correct: false),
      answer('a3', 'p1', 3, 'q3', correct: true),
      answer('a4', 'p1b', 1, 'q3', correct: true),
    ]);
    // A match that is still playing must not count either
    await database.matches.insert(
      match('m2', status: 'playing', finishedAt: null),
    );
    await database.participants.insertAll(<Map<String, Object?>>[
      participant('p2', 'm2'),
    ]);
    await database.answers.insertAll(<Map<String, Object?>>[
      answer('a5', 'p2', 1, 'q1', correct: true),
    ]);

    final List<Map<String, Object?>> rows = await database.answers
        .findCategoryAccuracy();

    expect(rows, hasLength(2));
    expect(rows[0]['category'], 'General');
    expect(rows[0]['correct'], 1);
    expect(rows[0]['total'], 2);
    expect(rows[1]['category'], 'Science');
    expect(rows[1]['correct'], 1);
    expect(rows[1]['total'], 1);
  });
}
