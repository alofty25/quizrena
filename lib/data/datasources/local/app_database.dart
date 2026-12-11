import 'dart:io';
import 'dart:math';

import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'daos/cached_question_dao.dart';
import 'daos/category_dao.dart';
import 'daos/match_answer_dao.dart';
import 'daos/match_dao.dart';
import 'daos/match_participant_dao.dart';
import 'daos/pack_question_dao.dart';
import 'daos/pending_change_dao.dart';
import 'daos/pending_score_dao.dart';
import 'daos/player_dao.dart';
import 'daos/question_pack_dao.dart';
import 'migrations.dart';

/// The app's local SQLite database and its DAOs.
///
/// Only repositories should use it; screens and view-models go through a
/// repository.
class AppDatabase {
  AppDatabase._(this._db, this._reopen);

  static const String fileName = 'quizrena.db';

  Database? _db;
  final Future<Database> Function() _reopen;

  // Lock and unlock run one after another, in the order they were asked for
  Future<void> _pending = Future<void>.value();

  /// False while the app is in the background (see DatabaseLifecycle).
  bool get isOpen => _db != null;

  Database get db {
    final Database? db = _db;
    if (db == null) {
      throw StateError('The database is locked while the app is inactive');
    }
    return db;
  }

  PlayerDao get players => PlayerDao(db);
  CategoryDao get categories => CategoryDao(db);
  CachedQuestionDao get cachedQuestions => CachedQuestionDao(db);
  QuestionPackDao get questionPacks => QuestionPackDao(db);
  PackQuestionDao get packQuestions => PackQuestionDao(db);
  MatchDao get matches => MatchDao(db);
  MatchParticipantDao get participants => MatchParticipantDao(db);
  MatchAnswerDao get answers => MatchAnswerDao(db);
  PendingScoreDao get pendingScores => PendingScoreDao(db);
  PendingChangeDao get pendingChanges => PendingChangeDao(db);

  /// Opens the database, creating it on first launch and running any new
  /// migrations when the version goes up.
  ///
  /// On the phone the file is encrypted with SQLCipher using [password]
  /// (see DatabaseKey). Tests pass an ffi [factory] and no password, with
  /// [inMemoryDatabasePath] or a temp file as [path], and their own [steps]
  /// to check upgrades.
  static Future<AppDatabase> open({
    String? password,
    DatabaseFactory? factory,
    String? path,
    Map<int, List<String>> steps = migrations,
  }) async {
    final DatabaseFactory dbFactory = factory ?? databaseFactory;
    final String dbPath =
        path ?? join(await dbFactory.getDatabasesPath(), fileName);
    final int version = steps.keys.reduce(max);
    if (password != null) {
      await _encryptIfPlain(dbFactory, dbPath, password);
    }

    Future<Database> openFile() => dbFactory.openDatabase(
      dbPath,
      options: SqlCipherOpenDatabaseOptions(
        password: password,
        version: version,
        // SQLite ignores foreign keys unless this runs on every connection
        onConfigure: (Database db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (Database db, int to) => _migrate(db, 0, to, steps),
        onUpgrade: (Database db, int from, int to) =>
            _migrate(db, from, to, steps),
      ),
    );

    return AppDatabase._(await openFile(), openFile);
  }

  /// Phones that ran a build from before encryption have a plain SQLite
  /// file, which SQLCipher cannot open with a key. Copies it into an
  /// encrypted file, keeping the rows and the schema version, then puts the
  /// encrypted file in its place.
  static Future<void> _encryptIfPlain(
    DatabaseFactory dbFactory,
    String path,
    String password,
  ) async {
    if (!await isPlainSqlite(File(path))) {
      return;
    }
    final String encryptedPath = '$path-encrypted';
    // Left over if the app was killed in the middle of an earlier attempt
    await dbFactory.deleteDatabase(encryptedPath);

    final Database plain = await dbFactory.openDatabase(
      path,
      options: SqlCipherOpenDatabaseOptions(singleInstance: false),
    );
    try {
      final int version = await plain.getVersion();
      await plain.execute('ATTACH DATABASE ? AS encrypted KEY ?', <Object?>[
        encryptedPath,
        password,
      ]);
      await plain.rawQuery("SELECT sqlcipher_export('encrypted')");
      await plain.execute('PRAGMA encrypted.user_version = $version');
      await plain.execute('DETACH DATABASE encrypted');
    } finally {
      await plain.close();
    }

    await dbFactory.deleteDatabase(path);
    await File(encryptedPath).rename(path);
  }

  /// True for an unencrypted SQLite file: it starts with this header.
  /// An encrypted file starts with random bytes.
  static Future<bool> isPlainSqlite(File file) async {
    if (!await file.exists()) {
      return false;
    }
    final RandomAccessFile reader = await file.open();
    try {
      final List<int> header = await reader.read(16);
      return String.fromCharCodes(header) == 'SQLite format 3\u0000';
    } finally {
      await reader.close();
    }
  }

  static Future<void> _migrate(
    Database db,
    int from,
    int to,
    Map<int, List<String>> steps,
  ) async {
    for (int version = from + 1; version <= to; version++) {
      final Batch batch = db.batch();
      for (final String sql in steps[version]!) {
        batch.execute(sql);
      }
      await batch.commit(noResult: true);
    }
  }

  /// Closes the file, so its data is only on disk, encrypted, until
  /// [unlock]. Does nothing if already locked.
  Future<void> lock() {
    return _queue(() async {
      final Database? db = _db;
      _db = null;
      await db?.close();
    });
  }

  /// Reopens the file after [lock]. Does nothing if already open.
  Future<void> unlock() {
    return _queue(() async {
      _db ??= await _reopen();
    });
  }

  /// Completes when every lock and unlock asked for so far is done.
  Future<void> get settled => _pending;

  Future<void> close() => lock();

  Future<void> _queue(Future<void> Function() step) {
    final Future<void> next = _pending.then((_) => step());
    _pending = next.catchError((Object _) {});
    return next;
  }
}
