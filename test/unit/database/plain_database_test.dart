import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('quizrena');
  });

  tearDown(() => dir.delete(recursive: true));

  test('a database from before encryption is seen as plain', () async {
    final String path = join(dir.path, 'old.db');
    final AppDatabase database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    await database.close();

    expect(await AppDatabase.isPlainSqlite(File(path)), isTrue);
  });

  test('an encrypted file is not seen as plain', () async {
    final File file = File(join(dir.path, 'encrypted.db'));
    // SQLCipher files start with a random salt instead of the header
    await file.writeAsBytes(
      List<int>.generate(4096, (int i) => (i * 37) % 256),
    );

    expect(await AppDatabase.isPlainSqlite(file), isFalse);
  });

  test('a missing file is not seen as plain', () async {
    expect(
      await AppDatabase.isPlainSqlite(File(join(dir.path, 'none.db'))),
      isFalse,
    );
  });
}
