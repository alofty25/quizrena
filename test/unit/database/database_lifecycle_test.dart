import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/datasources/local/database_key.dart';
import 'package:quizrena/data/datasources/local/database_lifecycle.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  late Directory dir;
  late AppDatabase database;

  setUp(() async {
    // A real file: an in-memory database would be empty after reopening
    dir = await Directory.systemTemp.createTemp('quizrena');
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: join(dir.path, 'lifecycle.db'),
    );
    await database.categories.upsertAll(<Map<String, Object?>>[
      <String, Object?>{
        'id': 9,
        'name': 'General Knowledge',
        'last_updated': 1,
      },
    ]);
  });

  tearDown(() async {
    await database.close();
    await dir.delete(recursive: true);
  });

  group('lock and unlock', () {
    test('a locked database cannot be read', () async {
      await database.lock();

      expect(database.isOpen, isFalse);
      expect(() => database.categories, throwsStateError);
    });

    test('unlocking reopens it with the data kept', () async {
      await database.lock();
      await database.unlock();

      expect(database.isOpen, isTrue);
      expect(
        (await database.categories.findById(9))!['name'],
        'General Knowledge',
      );
    });

    test('locking or unlocking twice is harmless', () async {
      await database.lock();
      await database.lock();
      await database.unlock();
      await database.unlock();

      expect(database.isOpen, isTrue);
      expect(await database.categories.findAll(), hasLength(1));
    });

    test('quick background and resume runs in order', () async {
      database.lock();
      database.unlock();
      database.lock();
      database.unlock();
      await database.settled;

      expect(database.isOpen, isTrue);
      expect(await database.categories.findAll(), hasLength(1));
    });
  });

  group('app lifecycle', () {
    late DatabaseLifecycle lifecycle;

    setUp(() {
      lifecycle = DatabaseLifecycle(database)..start();
    });

    tearDown(() => lifecycle.stop());

    test('background locks the database and resume unlocks it', () async {
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.paused);
      await database.settled;
      expect(database.isOpen, isFalse);

      lifecycle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await database.settled;
      expect(database.isOpen, isTrue);
      expect(await database.categories.findById(9), isNotNull);
    });

    test('a dialog or the notification shade keeps it open', () async {
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.inactive);
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.hidden);
      await database.settled;

      expect(database.isOpen, isTrue);
    });

    test('closing the app locks the database', () async {
      lifecycle.didChangeAppLifecycleState(AppLifecycleState.detached);
      await database.settled;

      expect(database.isOpen, isFalse);
    });
  });

  group('database key', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues(<String, String>{}));

    test('is made once and then read back from secure storage', () async {
      final String first = await DatabaseKey().read();
      final String second = await DatabaseKey().read();

      expect(first, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(second, first);
      expect(
        await const FlutterSecureStorage().read(key: StorageKeys.databaseKey),
        first,
      );
    });

    test('is different on every install', () async {
      final String first = await DatabaseKey().read();
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      final String second = await DatabaseKey().read();

      expect(second, isNot(first));
    });
  });
}
