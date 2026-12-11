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
  AppDatabase._(this.db)
    : players = PlayerDao(db),
      categories = CategoryDao(db),
      cachedQuestions = CachedQuestionDao(db),
      questionPacks = QuestionPackDao(db),
      packQuestions = PackQuestionDao(db),
      matches = MatchDao(db),
      participants = MatchParticipantDao(db),
      answers = MatchAnswerDao(db),
      pendingScores = PendingScoreDao(db),
      pendingChanges = PendingChangeDao(db);

  static const String fileName = 'quizrena.db';

  final Database db;
  final PlayerDao players;
  final CategoryDao categories;
  final CachedQuestionDao cachedQuestions;
  final QuestionPackDao questionPacks;
  final PackQuestionDao packQuestions;
  final MatchDao matches;
  final MatchParticipantDao participants;
  final MatchAnswerDao answers;
  final PendingScoreDao pendingScores;
  final PendingChangeDao pendingChanges;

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

    final Database db = await dbFactory.openDatabase(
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
    return AppDatabase._(db);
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

  Future<void> close() => db.close();
}
