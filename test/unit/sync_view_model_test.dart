import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/repositories/score_sync_repository.dart';
import 'package:quizrena/viewmodels/auth_session_viewmodel.dart';
import 'package:quizrena/viewmodels/sync_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/fake_sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase database;
  late FakeScoreRemote remote;
  late FakeConnectivity connectivity;
  late AuthSessionViewModel session;
  late SyncViewModel sync;
  late DateTime now;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    now = DateTime.utc(2026, 12, 15, 12);
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    remote = FakeScoreRemote();
    connectivity = FakeConnectivity();
    session = AuthSessionViewModel()
      ..markAuthenticated(userId: 'uid-1', nickname: 'Mona');
    sync = SyncViewModel(
      repository: ScoreSyncRepository(
        database: database,
        remote: remote,
        clock: () => now,
      ),
      connectivity: connectivity,
      session: session,
    );
  });

  tearDown(() async {
    sync.dispose();
    await database.close();
  });

  /// Waits for the run that an event (reconnect, login...) started.
  Future<void> settle() async {
    await pumpEventQueue();
    await sync.sync();
  }

  test('uploads on app start', () async {
    await queueScore(database, 'a');

    await sync.start();

    expect(remote.scores['a']!.nickname, 'Mona');
    expect(sync.waitingCount, 0);
    expect(sync.isUploading, isFalse);
  });

  test(
    'offline scores wait, then upload when the connection returns',
    () async {
      connectivity.online = false;
      await queueScore(database, 'a');
      await sync.start();

      expect(remote.tried, isEmpty);
      expect(sync.waitingCount, 1);

      connectivity.change(true);
      await settle();

      expect(remote.scores.keys, ['a']);
      expect(sync.waitingCount, 0);
    },
  );

  test('a reconnect does not wait for the backoff', () async {
    remote.reachable = false;
    await queueScore(database, 'a');
    await sync.start();
    expect(sync.waitingCount, 1);

    remote.reachable = true;
    await sync.sync();
    expect(remote.tried, hasLength(1), reason: 'the 30 s are not over');

    connectivity.change(true);
    await settle();
    expect(remote.scores, hasLength(1));
  });

  test('retryNow does not wait for the backoff', () async {
    remote.reachable = false;
    await queueScore(database, 'a');
    await sync.start();

    remote.reachable = true;
    await sync.retryNow();

    expect(remote.scores, hasLength(1));
  });

  test('uploads after login, and only that player\'s scores', () async {
    await session.signOut();
    await queueScore(database, 'a');
    await queueScore(database, 'b', playerId: 'uid-2');
    await sync.start();
    expect(sync.waitingCount, 0);
    expect(remote.tried, isEmpty);

    session.markAuthenticated(userId: 'uid-2');
    await settle();

    expect(remote.scores.keys, ['b']);
  });

  test('signing out hides the waiting scores', () async {
    connectivity.online = false;
    await queueScore(database, 'a');
    await sync.start();
    expect(sync.waitingCount, 1);

    await session.signOut();
    await settle();

    expect(sync.waitingCount, 0);
  });

  test('uploads when the app is resumed', () async {
    await sync.start();
    await queueScore(database, 'a');

    sync.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await settle();

    expect(remote.scores, hasLength(1));
  });

  test('a locked database stops the sync without an error', () async {
    await database.lock();

    await expectLater(sync.start(), completes);

    expect(sync.isUploading, isFalse);
  });

  test('a resume during a run that fails is not lost', () async {
    // A real file: an in-memory database would be empty after reopening
    final Directory dir = await Directory.systemTemp.createTemp('quizrena');
    final AppDatabase file = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: join(dir.path, 'resume.db'),
    );
    final SyncViewModel fileSync = SyncViewModel(
      repository: ScoreSyncRepository(database: file, remote: remote),
      connectivity: connectivity,
      session: session,
    );
    addTearDown(() async {
      fileSync.dispose();
      await file.close();
      await dir.delete(recursive: true);
    });
    remote.gate = Completer<void>();
    await queueScore(file, 'a');
    final Future<void> running = fileSync.start();
    while (remote.tried.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }

    // Away and back while the upload is still going: it ends before the
    // database is open again, so the first run cannot mark it as submitted
    await file.lock();
    unawaited(file.unlock());
    fileSync.didChangeAppLifecycleState(AppLifecycleState.resumed);
    remote.gate!.complete();
    await running;

    expect(remote.tried, ['a', 'a']);
    expect(remote.scores, hasLength(1));
    expect(fileSync.waitingCount, 0);
  });

  test('a failed score is retried when its wait is over', () async {
    remote.reachable = false;
    await queueScore(database, 'a');
    await sync.start();
    remote.reachable = true;

    // 50 ms before the 30 s are over, so the timer fires quickly
    now = now.add(const Duration(seconds: 29, milliseconds: 950));
    await sync.sync();
    expect(remote.tried, hasLength(1));

    now = now.add(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await sync.sync();
    expect(remote.scores, hasLength(1));
  });

  test('calls during an upload share one run and miss no score', () async {
    remote.gate = Completer<void>();
    await queueScore(database, 'a', createdAt: 1);
    final Future<void> first = sync.start();
    while (remote.tried.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    expect(sync.isUploading, isTrue);

    await queueScore(database, 'b', createdAt: 2);
    final Future<void> second = sync.sync();
    remote.gate!.complete();
    await Future.wait([first, second]);

    expect(remote.tried, ['a', 'b']);
    expect(sync.waitingCount, 0);
  });
}
