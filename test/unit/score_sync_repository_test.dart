import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/repositories/score_sync_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_sync.dart';

void main() {
  late AppDatabase database;
  late FakeScoreRemote remote;
  late ScoreSyncRepository repository;
  late DateTime now;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    now = DateTime.utc(2026, 12, 15, 12);
    remote = FakeScoreRemote();
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repository = ScoreSyncRepository(
      database: database,
      remote: remote,
      clock: () => now,
    );
  });

  tearDown(() => database.close());

  Future<Map<String, Object?>> row(String id) async {
    return (await database.db.query(
      'pending_scores',
      where: 'participant_id = ?',
      whereArgs: <Object?>[id],
    )).single;
  }

  test('uploads the oldest score first and marks it submitted', () async {
    await queueScore(database, 'new', createdAt: 2000);
    await queueScore(database, 'old', createdAt: 1000);

    await repository.uploadWaiting('uid-1', nickname: 'Mona');

    expect(remote.tried, ['old', 'new']);
    expect((await row('old'))['status'], 'submitted');
    expect(await repository.countWaiting('uid-1'), 0);
    expect(await repository.timeUntilNext('uid-1'), isNull);

    final uploaded = remote.scores['old']!;
    expect(uploaded.uid, 'uid-1');
    expect(uploaded.nickname, 'Mona');
    expect(uploaded.score, 500);
    expect(uploaded.correctCount, 4);
    expect(uploaded.questionCount, 5);
    expect(uploaded.weekKey, '2026-W51');
    expect(uploaded.difficulty, 'medium');
  });

  test('keeps the best score of the week', () async {
    await queueScore(database, 'a', score: 300, createdAt: 1);
    await queueScore(database, 'b', score: 700, createdAt: 2);
    await queueScore(database, 'c', score: 400, createdAt: 3);

    await repository.uploadWaiting('uid-1');

    expect(remote.scores, hasLength(3));
    expect(remote.weekly.values.single.participantId, 'b');
  });

  test('guests and other accounts stay queued', () async {
    await queueScore(database, 'mine');
    await queueScore(database, 'other', playerId: 'uid-2');
    await queueScore(database, 'guest', playerId: 'guest-local', isGuest: true);

    await repository.uploadWaiting('uid-1');
    await repository.uploadWaiting('guest-local');

    expect(remote.tried, ['mine']);
    expect(await repository.countWaiting('guest-local'), 0);
    expect(await repository.countWaiting('uid-2'), 1);
    expect((await row('guest'))['status'], 'pending');
  });

  test('a connection error stops the run and keeps the scores', () async {
    await queueScore(database, 'a', createdAt: 1);
    await queueScore(database, 'b', createdAt: 2);
    remote.reachable = false;

    await repository.uploadWaiting('uid-1');

    expect(remote.tried, ['a']);
    final Map<String, Object?> failed = await row('a');
    expect(failed['status'], 'failed');
    expect(failed['attempts'], 1);
    expect(failed['last_error'], 'unavailable');
    expect((await row('b'))['attempts'], 0);
    expect(await repository.countWaiting('uid-1'), 2);
  });

  test('a refused score does not block the next one', () async {
    await queueScore(database, 'bad', createdAt: 1);
    await queueScore(database, 'good', createdAt: 2);
    remote.refused.add('bad');

    await repository.uploadWaiting('uid-1');

    expect(remote.scores.keys, ['good']);
    expect((await row('bad'))['status'], 'failed');
  });

  test('a failed score waits its turn unless told to ignore it', () async {
    await queueScore(database, 'a');
    remote.reachable = false;
    await repository.uploadWaiting('uid-1');
    remote.reachable = true;

    now = now.add(const Duration(seconds: 10));
    expect(
      await repository.timeUntilNext('uid-1'),
      const Duration(seconds: 20),
    );
    await repository.uploadWaiting('uid-1');
    expect(remote.scores, isEmpty);

    await repository.uploadWaiting('uid-1', ignoreWait: true);
    expect(remote.scores, hasLength(1));
  });

  test('a failed score is due again after the wait', () async {
    await queueScore(database, 'a');
    remote.reachable = false;
    await repository.uploadWaiting('uid-1');
    remote.reachable = true;

    now = now.add(const Duration(seconds: 30));
    expect(await repository.timeUntilNext('uid-1'), Duration.zero);
    await repository.uploadWaiting('uid-1');
    expect(remote.scores, hasLength(1));
  });

  test('the wait doubles up to 15 minutes', () {
    expect(
      [for (int i = 1; i <= 7; i++) ScoreSyncRepository.delayAfter(i)],
      const [
        Duration(seconds: 30),
        Duration(minutes: 1),
        Duration(minutes: 2),
        Duration(minutes: 4),
        Duration(minutes: 8),
        Duration(minutes: 15),
        Duration(minutes: 15),
      ],
    );
    expect(ScoreSyncRepository.delayAfter(1000), const Duration(minutes: 15));
  });

  test('never uploads the name stored with the match', () async {
    await queueScore(database, 'a');

    await repository.uploadWaiting('uid-1');

    expect(remote.scores['a']!.nickname, 'Player');
  });

  test('nicknames keep to 3-15 characters', () {
    expect(ScoreSyncRepository.publicNickname(' Mona '), 'Mona');
    expect(ScoreSyncRepository.publicNickname('Al'), 'Player');
    expect(ScoreSyncRepository.publicNickname('A' * 20), 'A' * 15);
  });

  test('a score queued before the app was killed is still uploaded', () async {
    final Directory dir = await Directory.systemTemp.createTemp('quizrena');
    addTearDown(() => dir.delete(recursive: true));
    Future<AppDatabase> open() => AppDatabase.open(
      factory: databaseFactoryFfi,
      path: join(dir.path, 'sync.db'),
    );

    final AppDatabase before = await open();
    await queueScore(before, 'a');
    await before.close();

    final AppDatabase after = await open();
    await ScoreSyncRepository(
      database: after,
      remote: remote,
    ).uploadWaiting('uid-1');
    await after.close();

    expect(remote.scores.keys, ['a']);
  });

  test('a score is not counted twice if the app closes mid-upload', () async {
    final Directory dir = await Directory.systemTemp.createTemp('quizrena');
    addTearDown(() => dir.delete(recursive: true));
    final AppDatabase file = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: join(dir.path, 'locked.db'),
    );
    final ScoreSyncRepository sync = ScoreSyncRepository(
      database: file,
      remote: _LockingRemote(file, remote),
    );
    await queueScore(file, 'a');

    // Uploaded, but the database is locked before that can be written down
    await expectLater(sync.uploadWaiting('uid-1'), throwsStateError);
    expect(remote.scores, hasLength(1));

    await file.unlock();
    expect(await sync.countWaiting('uid-1'), 1);
    await ScoreSyncRepository(
      database: file,
      remote: remote,
    ).uploadWaiting('uid-1');

    expect(remote.tried, ['a', 'a']);
    expect(remote.scores, hasLength(1));
    expect(await sync.countWaiting('uid-1'), 0);
    await file.close();
  });
}

/// The app goes to the background right after an upload.
class _LockingRemote extends FakeScoreRemote {
  _LockingRemote(this.database, this.inner);

  final AppDatabase database;
  final FakeScoreRemote inner;

  @override
  Future<void> upload(score) async {
    await inner.upload(score);
    await database.lock();
  }
}
