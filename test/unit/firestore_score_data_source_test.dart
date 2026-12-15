import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/errors/sync_exception.dart';
import 'package:quizrena/data/datasources/firebase/score_remote_data_source.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/models/score_upload.dart';
import 'package:quizrena/data/repositories/match_repository.dart';
import 'package:quizrena/data/repositories/score_sync_repository.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_sync.dart';

/// Runs the app's real upload code against an in-memory Firestore.
void main() {
  late FakeFirebaseFirestore firestore;
  late FirestoreScoreDataSource remote;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    firestore = FakeFirebaseFirestore();
    remote = FirestoreScoreDataSource(firestore);
  });

  ScoreUpload upload(
    String id,
    int score, {
    String uid = 'uid-1',
    String weekKey = '2026-W51',
    String? challengeId,
  }) {
    return ScoreUpload(
      participantId: id,
      uid: uid,
      nickname: 'Mona',
      score: score,
      correctCount: 4,
      questionCount: 5,
      weekKey: weekKey,
      finishedAt: DateTime.utc(2026, 12, 15, 12),
      difficulty: 'medium',
      challengeId: challengeId,
    );
  }

  Future<List<Map<String, dynamic>>> documents(String collection) async {
    final QuerySnapshot<Map<String, dynamic>> all = await firestore
        .collection(collection)
        .get();
    return [for (final doc in all.docs) doc.data()];
  }

  Future<Map<String, dynamic>> weekly(String id) async =>
      (await firestore.collection('weekly_scores').doc(id).get()).data()!;

  group('a retried score counts once', () {
    test('uploading the same score twice leaves one entry', () async {
      await remote.upload(upload('p1', 500));
      await remote.upload(upload('p1', 500));

      expect(await documents('scores'), hasLength(1));
      expect(await documents('weekly_scores'), hasLength(1));
    });

    test('a retry does not change the saved score', () async {
      await remote.upload(upload('p1', 500));
      await remote.upload(upload('p1', 900));

      expect((await documents('scores')).single['score'], 500);
      expect((await weekly('2026-W51_uid-1'))['score'], 500);
    });

    test('forcing a queued score to upload again leaves one entry', () async {
      final AppDatabase database = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(database.close);
      final ScoreSyncRepository repository = ScoreSyncRepository(
        database: database,
        remote: remote,
      );
      await queueScore(database, 'p1');
      await repository.uploadWaiting('uid-1', nickname: 'Mona');

      // As if the answer of the first upload never arrived
      await database.db.update('pending_scores', <String, Object?>{
        'status': 'pending',
      });
      await repository.uploadWaiting(
        'uid-1',
        nickname: 'Mona',
        ignoreWait: true,
      );

      expect(await documents('scores'), hasLength(1));
      expect(await repository.countWaiting('uid-1'), 0);
    });

    test('never replaces a score of another player', () async {
      await remote.upload(upload('p1', 500));

      await expectLater(
        remote.upload(upload('p1', 900, uid: 'uid-2')),
        throwsStateError,
      );
      expect((await documents('scores')).single['uid'], 'uid-1');
    });
  });

  group('the best score of the week stays', () {
    test('a lower or equal score does not replace it', () async {
      await remote.upload(upload('p1', 700));
      await remote.upload(upload('p2', 400));
      await remote.upload(upload('p3', 700));

      expect(await documents('scores'), hasLength(3));
      final Map<String, dynamic> best = await weekly('2026-W51_uid-1');
      expect(best['score'], 700);
      expect(best['participantId'], 'p1');
    });

    test('a higher score replaces it', () async {
      await remote.upload(upload('p1', 400));
      await remote.upload(upload('p2', 700));

      final Map<String, dynamic> best = await weekly('2026-W51_uid-1');
      expect(best['score'], 700);
      expect(best['participantId'], 'p2');
    });

    test('every player and week has its own best score', () async {
      await remote.upload(upload('p1', 700));
      await remote.upload(upload('p2', 300, weekKey: '2026-W52'));
      await remote.upload(upload('p3', 500, uid: 'uid-2'));

      expect((await weekly('2026-W51_uid-1'))['score'], 700);
      expect((await weekly('2026-W52_uid-1'))['score'], 300);
      expect((await weekly('2026-W51_uid-2'))['score'], 500);
    });
  });

  group('the first attempt at a challenge counts', () {
    const String results = 'challenges/c1/results';

    test('a second attempt does not change the result', () async {
      await remote.upload(upload('p1', 300, challengeId: 'c1'));
      await remote.upload(upload('p2', 900, challengeId: 'c1'));

      final Map<String, dynamic> result = (await documents(results)).single;
      expect(result['score'], 300);
      expect(result['participantId'], 'p1');
    });

    test('every player has their own result', () async {
      await remote.upload(upload('p1', 300, challengeId: 'c1'));
      await remote.upload(upload('p2', 900, uid: 'uid-2', challengeId: 'c1'));

      expect(await documents(results), hasLength(2));
    });

    test('challenge scores stay off the leaderboards', () async {
      await remote.upload(upload('p1', 300, challengeId: 'c1'));

      expect(await documents('scores'), isEmpty);
      expect(await documents('weekly_scores'), isEmpty);
    });

    test('a saved challenge match is uploaded through the queue', () async {
      final AppDatabase database = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(database.close);
      await MatchRepository(database: database).saveChallengeMatch(
        challengeId: 'c1',
        playerId: 'uid-1',
        displayName: 'Mona',
        records: buildSampleRecords(5),
        score: 640,
        bestStreak: 3,
      );

      await ScoreSyncRepository(
        database: database,
        remote: remote,
      ).uploadWaiting('uid-1', nickname: 'Mona');

      final Map<String, dynamic> result = (await documents(results)).single;
      expect(result['score'], 640);
      expect(result['nickname'], 'Mona');
      expect(await documents('scores'), isEmpty);
    });
  });

  test('saves what the leaderboards need', () async {
    await remote.upload(upload('p1', 500));

    expect((await documents('scores')).single, <String, Object?>{
      'uid': 'uid-1',
      'nickname': 'Mona',
      'score': 500,
      'correctCount': 4,
      'questionCount': 5,
      'categoryId': null,
      'difficulty': 'medium',
      'weekKey': '2026-W51',
      'finishedAt': Timestamp.fromDate(DateTime.utc(2026, 12, 15, 12)),
    });
  });

  group('errors', () {
    test('an unreachable server is a connection error', () async {
      final ScoreRemoteDataSource offline = FirestoreScoreDataSource(
        _FailingFirestore('unavailable'),
      );

      await expectLater(
        offline.upload(upload('p1', 500)),
        throwsA(isA<SyncConnectionException>()),
      );
    });

    test('a refused write is not a connection error', () async {
      final ScoreRemoteDataSource refused = FirestoreScoreDataSource(
        _FailingFirestore('permission-denied'),
      );

      await expectLater(
        refused.upload(upload('p1', 500)),
        throwsA(isA<FirebaseException>()),
      );
    });
  });
}

class _FailingFirestore extends FakeFirebaseFirestore {
  _FailingFirestore(this.code);

  final String code;

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    throw FirebaseException(plugin: 'cloud_firestore', code: code);
  }
}
