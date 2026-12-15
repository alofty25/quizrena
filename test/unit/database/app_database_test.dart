import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/datasources/local/migrations.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String playerId = 'uid-1';

Map<String, Object?> question(String id, int categoryId, {int? usedAt}) {
  return <String, Object?>{
    'id': id,
    'type': 'multiple',
    'category_id': categoryId,
    'difficulty': 'easy',
    'question': 'Question $id?',
    'correct_answer': 'A',
    'incorrect_answers': '["B","C","D"]',
    'used_at': usedAt,
  };
}

Map<String, Object?> match(
  String id, {
  int? categoryId,
  int questionCount = 10,
  String status = 'finished',
  int? finishedAt,
}) {
  return <String, Object?>{
    'id': id,
    'mode': 'solo',
    'category_id': categoryId,
    'question_count': questionCount,
    'status': status,
    'started_at': 1000,
    'finished_at': finishedAt,
  };
}

Map<String, Object?> participant(
  String id,
  String matchId, {
  String? player = playerId,
  int seat = 1,
  String name = 'Ahmed',
  int correctCount = 0,
}) {
  return <String, Object?>{
    'id': id,
    'match_id': matchId,
    'player_id': player,
    'seat': seat,
    'display_name': name,
    'correct_count': correctCount,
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
    await database.players.insert(<String, Object?>{
      'id': playerId,
      'nickname': 'Ahmed',
      'is_guest': 0,
      'joined_at': 1000,
    });
    await database.categories.upsertAll(<Map<String, Object?>>[
      <String, Object?>{
        'id': 9,
        'name': 'General Knowledge',
        'last_updated': 1,
      },
      <String, Object?>{
        'id': 17,
        'name': 'Science & Nature',
        'last_updated': 2,
      },
    ]);
  });

  tearDown(() => database.close());

  group('schema', () {
    test('creates all 10 tables and the agreed indexes', () async {
      final List<Map<String, Object?>> rows = await database.db.rawQuery(
        "SELECT type, name FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
      );
      final Set<String> tables = rows
          .where((Map<String, Object?> row) => row['type'] == 'table')
          .map((Map<String, Object?> row) => row['name']! as String)
          .toSet();
      final Set<String> indexes = rows
          .where((Map<String, Object?> row) => row['type'] == 'index')
          .map((Map<String, Object?> row) => row['name']! as String)
          .toSet();

      expect(tables, <String>{
        'players',
        'categories',
        'cached_questions',
        'question_packs',
        'pack_questions',
        'matches',
        'match_participants',
        'match_answers',
        'pending_scores',
        'pending_changes',
      });
      expect(indexes, hasLength(15));
      expect(indexes, contains('idx_cached_questions_rotation'));
      expect(indexes, contains('idx_matches_history'));
      expect(indexes, contains('idx_pending_scores_queue'));
    });

    test('turns foreign keys on', () async {
      final List<Map<String, Object?>> rows = await database.db.rawQuery(
        'PRAGMA foreign_keys',
      );
      expect(rows.first['foreign_keys'], 1);
    });

    test('is at the latest migration version', () async {
      expect(await database.db.getVersion(), migrations.keys.last);
    });
  });

  group('inserts', () {
    test('player is stored and its nickname is taken, any case', () async {
      final Map<String, Object?>? player = await database.players.findById(
        playerId,
      );
      expect(player!['nickname'], 'Ahmed');
      expect(await database.players.isNicknameTaken('AHMED'), isTrue);
      expect(await database.players.isNicknameTaken('Sohila'), isFalse);
    });

    test('categories upsert refreshes a name without duplicating', () async {
      await database.categories.upsertAll(<Map<String, Object?>>[
        <String, Object?>{'id': 9, 'name': 'General', 'last_updated': 5},
      ]);
      final List<Map<String, Object?>> all = await database.categories
          .findAll();
      expect(all, hasLength(2));
      expect((await database.categories.findById(9))!['name'], 'General');
      expect(await database.categories.oldestUpdate(), 2);
    });

    test('cached question is stored once and keeps used_at', () async {
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9, usedAt: 50),
      ]);
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9),
      ]);
      final Map<String, Object?>? row = await database.cachedQuestions.findById(
        'q1',
      );
      expect(row!['used_at'], 50);
    });

    test('pack questions come back in position order', () async {
      await database.questionPacks.insert(<String, Object?>{
        'id': 'pack-1',
        'owner_id': playerId,
        'title': 'Movies',
        'last_updated': 1,
      });
      await database.packQuestions.insertAll(<Map<String, Object?>>[
        for (final int position in <int>[3, 1, 2])
          <String, Object?>{
            'id': 'pq-$position',
            'pack_id': 'pack-1',
            'position': position,
            'type': 'boolean',
            'question': 'Question $position?',
            'correct_answer': 'True',
            'incorrect_answers': '["False"]',
          },
      ]);
      final List<Map<String, Object?>> rows = await database.packQuestions
          .findByPack('pack-1');
      expect(rows.map((Map<String, Object?> row) => row['id']), <String>[
        'pq-1',
        'pq-2',
        'pq-3',
      ]);
    });

    test('answers come back in question order', () async {
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9),
        question('q2', 9),
      ]);
      await database.matches.insert(match('m1', finishedAt: 10));
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1'),
      ]);
      await database.answers.insertAll(<Map<String, Object?>>[
        <String, Object?>{
          'id': 'a2',
          'participant_id': 'p1',
          'question_number': 2,
          'cached_question_id': 'q2',
          'time_taken_ms': 900,
        },
        <String, Object?>{
          'id': 'a1',
          'participant_id': 'p1',
          'question_number': 1,
          'cached_question_id': 'q1',
          'chosen_answer': 'A',
          'is_correct': 1,
          'time_taken_ms': 1200,
        },
      ]);
      final List<Map<String, Object?>> rows = await database.answers
          .findByParticipant('p1');
      expect(rows.map((Map<String, Object?> row) => row['id']), <String>[
        'a1',
        'a2',
      ]);
    });

    test('pass-and-play names must be unique in a match', () async {
      await database.matches.insert(match('m1'));
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1', player: null, name: 'Mona'),
      ]);
      expect(
        database.participants.insertAll(<Map<String, Object?>>[
          participant('p2', 'm1', player: null, seat: 2, name: 'mona'),
        ]),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('foreign keys', () {
    test('rejects a cached question with an unknown category', () {
      expect(
        database.cachedQuestions.insertAll(<Map<String, Object?>>[
          question('q1', 999),
        ]),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('rejects a pack whose owner does not exist', () {
      expect(
        database.questionPacks.insert(<String, Object?>{
          'id': 'pack-1',
          'owner_id': 'nobody',
          'title': 'Movies',
          'last_updated': 1,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('rejects an answer with no question source', () async {
      await database.matches.insert(match('m1'));
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1'),
      ]);
      expect(
        database.answers.insert(<String, Object?>{
          'id': 'a1',
          'participant_id': 'p1',
          'question_number': 1,
          'time_taken_ms': 100,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('deleting a pack removes its questions', () async {
      await database.questionPacks.insert(<String, Object?>{
        'id': 'pack-1',
        'owner_id': playerId,
        'title': 'Movies',
        'last_updated': 1,
      });
      await database.packQuestions.insertAll(<Map<String, Object?>>[
        <String, Object?>{
          'id': 'pq-1',
          'pack_id': 'pack-1',
          'position': 1,
          'type': 'boolean',
          'question': 'Is it?',
          'correct_answer': 'True',
          'incorrect_answers': '["False"]',
        },
      ]);
      await database.questionPacks.delete('pack-1');
      expect(await database.packQuestions.findByPack('pack-1'), isEmpty);
    });

    test('a played pack cannot be hard-deleted', () async {
      await database.questionPacks.insert(<String, Object?>{
        'id': 'pack-1',
        'owner_id': playerId,
        'title': 'Movies',
        'last_updated': 1,
      });
      await database.matches.insert(<String, Object?>{
        ...match('m1'),
        'pack_id': 'pack-1',
      });
      expect(await database.matches.isPackPlayed('pack-1'), isTrue);
      expect(
        database.questionPacks.delete('pack-1'),
        throwsA(isA<DatabaseException>()),
      );
      await database.questionPacks.softDelete('pack-1', 99);
      expect(await database.questionPacks.findByOwner(playerId), isEmpty);
    });

    test('a soft-deleted pack title can be used again', () async {
      final Map<String, Object?> pack = <String, Object?>{
        'id': 'pack-1',
        'owner_id': playerId,
        'title': 'Movies',
        'last_updated': 1,
      };
      await database.questionPacks.insert(pack);
      final Map<String, Object?> sameTitle = <String, Object?>{
        ...pack,
        'id': 'pack-2',
      };
      await expectLater(
        database.questionPacks.insert(sameTitle),
        throwsA(isA<DatabaseException>()),
      );
      await database.questionPacks.softDelete('pack-1', 99);
      await database.questionPacks.insert(sameTitle);
      final List<Map<String, Object?>> packs = await database.questionPacks
          .findByOwner(playerId);
      expect(packs.single['id'], 'pack-2');
    });

    test('deleting a match removes its participants and answers', () async {
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9),
      ]);
      await database.matches.insert(match('m1'));
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1'),
      ]);
      await database.answers.insert(<String, Object?>{
        'id': 'a1',
        'participant_id': 'p1',
        'question_number': 1,
        'cached_question_id': 'q1',
        'time_taken_ms': 100,
      });
      await database.db.delete('matches', where: "id = 'm1'");
      expect(await database.participants.findByMatch('m1'), isEmpty);
      expect(await database.answers.findByParticipant('p1'), isEmpty);
    });
  });

  group('main queries', () {
    test('unused cached questions only come from the category', () async {
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9),
        question('q2', 9, usedAt: 10),
        question('q3', 9),
        question('q4', 17),
      ]);
      final List<Map<String, Object?>> rows = await database.cachedQuestions
          .findUnused(9);
      expect(
        rows.map((Map<String, Object?> row) => row['id']).toSet(),
        <String>{'q1', 'q3'},
      );
      expect(
        await database.cachedQuestions.findUnused(9, limit: 1),
        hasLength(1),
      );
      expect(
        await database.cachedQuestions.findUnused(9, difficulty: 'hard'),
        isEmpty,
      );
    });

    test('rotation marks questions used and resets the category', () async {
      await database.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9),
        question('q2', 9),
        question('q3', 17),
      ]);
      await database.cachedQuestions.markUsed(<String>['q1', 'q2'], 100);
      expect(await database.cachedQuestions.countUnused(9), 0);

      await database.cachedQuestions.resetCategory(9);
      expect(await database.cachedQuestions.countUnused(9), 2);
      expect(await database.cachedQuestions.countUnused(17), 1);
    });

    test('match history lists finished matches newest first', () async {
      await database.matches.insert(match('old', finishedAt: 100));
      await database.matches.insert(match('new', finishedAt: 300));
      await database.matches.insert(match('mid', finishedAt: 200));
      await database.matches.insert(match('live', status: 'playing'));
      for (final String id in <String>['old', 'new', 'mid', 'live']) {
        await database.participants.insertAll(<Map<String, Object?>>[
          participant('p-$id', id),
        ]);
      }
      final List<Map<String, Object?>> rows = await database.matches
          .findHistory(playerId);
      expect(rows.map((Map<String, Object?> row) => row['id']), <String>[
        'new',
        'mid',
        'old',
      ]);
      expect(rows.first['participant_id'], 'p-new');
    });

    test('accuracy is grouped per category', () async {
      await database.matches.insert(match('m1', categoryId: 9, finishedAt: 1));
      await database.matches.insert(match('m2', categoryId: 9, finishedAt: 2));
      await database.matches.insert(
        match('m3', categoryId: 17, questionCount: 5, finishedAt: 3),
      );
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1', correctCount: 8),
        participant('p2', 'm2', correctCount: 4),
        participant('p3', 'm3', correctCount: 5),
      ]);
      final List<Map<String, Object?>> rows = await database.participants
          .findAccuracyByCategory(playerId);

      expect(rows, hasLength(2));
      expect(rows[0]['category_name'], 'General Knowledge');
      expect(rows[0]['correct'], 12);
      expect(rows[0]['total'], 20);
      expect(rows[0]['accuracy'], 60.0);
      expect(rows[1]['category_name'], 'Science & Nature');
      expect(rows[1]['accuracy'], 100.0);
    });

    test('pending scores lists waiting scores oldest first', () async {
      await database.matches.insert(match('m1'));
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1'),
        participant('p2', 'm1', player: null, seat: 2, name: 'Mona'),
        participant('p3', 'm1', player: null, seat: 3, name: 'Sara'),
      ]);
      for (final (String id, int createdAt) in <(String, int)>[
        ('p1', 30),
        ('p2', 10),
        ('p3', 20),
      ]) {
        await database.pendingScores.enqueue(<String, Object?>{
          'participant_id': id,
          'week_key': '2026-W50',
          'created_at': createdAt,
        });
      }
      await database.pendingScores.markSubmitted('p3', 40);
      await database.pendingScores.markFailed('p2', 40, 'offline');

      final List<Map<String, Object?>> rows = await database.pendingScores
          .findWaiting();
      expect(
        rows.map((Map<String, Object?> row) => row['participant_id']),
        <String>['p2', 'p1'],
      );
      expect(rows.first['attempts'], 1);
      expect(rows.first['last_error'], 'offline');
      expect(await database.pendingScores.countWaiting(), 2);
    });

    test('a score is only queued once', () async {
      await database.matches.insert(match('m1'));
      await database.participants.insertAll(<Map<String, Object?>>[
        participant('p1', 'm1'),
      ]);
      final Map<String, Object?> score = <String, Object?>{
        'participant_id': 'p1',
        'week_key': '2026-W50',
        'created_at': 1,
      };
      await database.pendingScores.enqueue(score);
      await database.pendingScores.enqueue(score);
      expect(await database.pendingScores.countWaiting(), 1);
    });

    test('pending changes keeps one row per entity', () async {
      final Map<String, Object?> change = <String, Object?>{
        'id': 'c1',
        'entity_type': 'pack',
        'entity_id': 'pack-1',
        'operation': 'create',
        'created_at': 1,
      };
      await database.pendingChanges.insert(change);
      expect(
        database.pendingChanges.insert(<String, Object?>{
          ...change,
          'id': 'c2',
        }),
        throwsA(isA<DatabaseException>()),
      );
      final Map<String, Object?>? row = await database.pendingChanges
          .findByEntity('pack', 'pack-1');
      expect(row!['id'], 'c1');
      expect(await database.pendingChanges.findWaiting(), hasLength(1));
    });
  });

  group('upgrade', () {
    test('a new version keeps the existing rows', () async {
      final Directory dir = await Directory.systemTemp.createTemp('quizrena');
      final String path = join(dir.path, 'upgrade.db');
      addTearDown(() => dir.delete(recursive: true));

      final AppDatabase current = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
      );
      await current.categories.upsertAll(<Map<String, Object?>>[
        <String, Object?>{
          'id': 9,
          'name': 'General Knowledge',
          'last_updated': 1,
        },
      ]);
      await current.cachedQuestions.insertAll(<Map<String, Object?>>[
        question('q1', 9),
      ]);
      await current.close();

      final int next = migrations.keys.last + 1;
      final AppDatabase upgraded = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
        steps: <int, List<String>>{
          ...migrations,
          next: <String>['ALTER TABLE categories ADD COLUMN icon TEXT'],
        },
      );
      addTearDown(upgraded.close);

      expect(await upgraded.db.getVersion(), next);
      final Map<String, Object?>? category = await upgraded.categories.findById(
        9,
      );
      expect(category!['name'], 'General Knowledge');
      expect(category.containsKey('icon'), isTrue);
      expect(await upgraded.cachedQuestions.findById('q1'), isNotNull);
    });

    test(
      'version 2 keeps challenge matches and allows one per player',
      () async {
        final Directory dir = await Directory.systemTemp.createTemp('quizrena');
        final String path = join(dir.path, 'challenge.db');
        addTearDown(() => dir.delete(recursive: true));
        Map<String, Object?> match(String id) => <String, Object?>{
          'id': id,
          'mode': 'challenge',
          'challenge_id': 'c1',
          'question_count': 5,
          'status': 'finished',
          'started_at': 1,
          'finished_at': 2,
        };

        final AppDatabase v1 = await AppDatabase.open(
          factory: databaseFactoryFfi,
          path: path,
          steps: <int, List<String>>{1: migrations[1]!},
        );
        await v1.matches.insert(match('m1'));
        await expectLater(
          v1.matches.insert(match('m2')),
          throwsA(isA<DatabaseException>()),
        );
        await v1.close();

        final AppDatabase v2 = await AppDatabase.open(
          factory: databaseFactoryFfi,
          path: path,
        );
        addTearDown(v2.close);

        expect(await v2.matches.findById('m1'), isNotNull);
        await v2.matches.insert(match('m2'));
        expect(await v2.matches.findById('m2'), isNotNull);
      },
    );
  });
}
