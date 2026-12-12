import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/repositories/home_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Map<String, Object?> match(
    String id, {
      String status = 'finished',
      int? finishedAt,
      String? dailyDate,
    }) {
  return <String, Object?>{
    'id': id,
    'mode': 'solo',
    'question_count': 10,
    'status': status,
    'started_at': 1000,
    'finished_at': finishedAt,
    'daily_date': dailyDate,
  };
}

Map<String, Object?> participant(String id, String matchId, {int score = 0}) {
  return <String, Object?>{
    'id': id,
    'match_id': matchId,
    'seat': 1,
    'display_name': 'Sohila',
    'score': score,
  };
}

int at(int day, int hour) => DateTime(2026, 12, day, hour).millisecondsSinceEpoch;

void main() {
  late AppDatabase database;
  late HomeRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repository = HomeRepository(database: database);
  });

  tearDown(() => database.close());

  test('played days lists each finished day once, newest first', () async {
    await database.matches.insert(match('m1', finishedAt: at(10, 9)));
    await database.matches.insert(match('m2', finishedAt: at(10, 18)));
    await database.matches.insert(match('m3', finishedAt: at(8, 12)));
    // Not finished: must not count
    await database.matches.insert(
      match('m4', status: 'playing', finishedAt: null),
    );

    expect(await repository.getPlayedDays(), <DateTime>[
      DateTime(2026, 12, 10),
      DateTime(2026, 12, 8),
    ]);
  });

  test('no matches means no played days', () async {
    expect(await repository.getPlayedDays(), isEmpty);
  });

  test('daily score is null until the daily challenge is finished', () async {
    expect(await repository.getDailyScore(DateTime(2026, 12, 12)), isNull);

    await database.matches.insert(
      match('d1', status: 'playing', dailyDate: '2026-12-12'),
    );
    await database.participants.insertAll([participant('p1', 'd1', score: 90)]);
    expect(await repository.getDailyScore(DateTime(2026, 12, 12)), isNull);

    await database.matches.finish('d1', at(12, 10));
    expect(await repository.getDailyScore(DateTime(2026, 12, 12)), 90);
  });

  test('daily key uses YYYY-MM-DD', () {
    expect(HomeRepository.dailyKey(DateTime(2026, 3, 5)), '2026-03-05');
  });
}