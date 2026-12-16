import 'dart:convert';

import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../core/utils/uuid.dart';
import '../datasources/local/app_database.dart';
import '../datasources/local/daos/match_dao.dart';
import '../models/match_answer_record.dart';
import '../models/question_model.dart';

/// Identifiers returned after persisting a finished match and queueing its
/// score.
class SavedMatchResult {
  const SavedMatchResult({
    required this.matchId,
    required this.participantId,
    required this.weekKey,
    this.isRepeat = false,
  });

  final String matchId;
  final String participantId;
  final String weekKey;

  /// The player already finished this challenge: nothing was saved, and the
  /// ids are those of the first attempt.
  final bool isRepeat;
}

/// Saves completed matches into local SQLite history (`matches`,
/// `match_participants`, `match_answers`) and enqueues scores for upload
/// (`pending_scores`).
class MatchRepository {
  MatchRepository({required this._database, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final DateTime Function() _clock;

  /// Persists a finished solo match atomically and queues its participant score
  /// in `pending_scores` for leaderboard synchronization.
  Future<SavedMatchResult> saveSoloMatch({
    required String playerId,
    required String displayName,
    required List<MatchAnswerRecord> records,
    required int score,
    required int bestStreak,
    bool isGuest = false,
    bool usedFiftyFifty = false,
    bool usedSkip = false,
    int? categoryId,
    String? difficulty,
    DateTime? startedAt,
  }) {
    return _saveMatch(
      mode: 'solo',
      playerId: playerId,
      displayName: displayName,
      records: records,
      score: score,
      bestStreak: bestStreak,
      isGuest: isGuest,
      usedFiftyFifty: usedFiftyFifty,
      usedSkip: usedSkip,
      categoryId: categoryId,
      difficulty: difficulty,
      startedAt: startedAt,
    );
  }

  /// Persists a finished challenge and queues its result for upload.
  ///
  /// Only the player's first finished attempt counts. A later one is not
  /// saved, see [SavedMatchResult.isRepeat].
  Future<SavedMatchResult> saveChallengeMatch({
    required String challengeId,
    required String playerId,
    required String displayName,
    required List<MatchAnswerRecord> records,
    required int score,
    required int bestStreak,
    bool isGuest = false,
    bool usedFiftyFifty = false,
    bool usedSkip = false,
    int? categoryId,
    String? difficulty,
    DateTime? startedAt,
  }) {
    return _saveMatch(
      mode: 'challenge',
      challengeId: challengeId,
      playerId: playerId,
      displayName: displayName,
      records: records,
      score: score,
      bestStreak: bestStreak,
      isGuest: isGuest,
      usedFiftyFifty: usedFiftyFifty,
      usedSkip: usedSkip,
      categoryId: categoryId,
      difficulty: difficulty,
      startedAt: startedAt,
    );
  }

  Future<SavedMatchResult> _saveMatch({
    required String mode,
    String? challengeId,
    required String playerId,
    required String displayName,
    required List<MatchAnswerRecord> records,
    required int score,
    required int bestStreak,
    required bool isGuest,
    required bool usedFiftyFifty,
    required bool usedSkip,
    required int? categoryId,
    required String? difficulty,
    required DateTime? startedAt,
  }) async {
    if (records.length < 5 || records.length > 50) {
      throw ArgumentError.value(
        records.length,
        'records',
        'A match must contain between 5 and 50 question records.',
      );
    }

    final DateTime finishedTime = _clock();
    final int finishedAtMs = finishedTime.millisecondsSinceEpoch;
    final int startedAtMs =
        startedAt?.millisecondsSinceEpoch ??
        (finishedAtMs -
            records.fold<int>(
              0,
              (int sum, MatchAnswerRecord r) => sum + r.timeTakenMs,
            ));

    final String matchId = newUuid();
    // Also the id of the score's Firestore document
    final String participantId = newUuid();
    final String weekKey = isoWeekKey(finishedTime.toUtc());
    final String normalizedNickname = _normalizeNickname(displayName);
    final int correctCount = records
        .where((MatchAnswerRecord r) => r.isCorrect)
        .length;
    final String? normalizedDifficulty = _normalizeDifficulty(difficulty);

    return _database.db.transaction((Transaction txn) async {
      // Inside the transaction, so two saves at once cannot both be first
      if (challengeId != null) {
        final Map<String, Object?>? first = await MatchDao(txn)
            .findChallengeAttempt(challengeId, playerId);
        if (first != null) {
          return SavedMatchResult(
            matchId: first['match_id']! as String,
            participantId: first['participant_id']! as String,
            weekKey: isoWeekKey(
              DateTime.fromMillisecondsSinceEpoch(
                first['finished_at']! as int,
                isUtc: true,
              ),
            ),
            isRepeat: true,
          );
        }
      }

      await _ensurePlayer(
        txn,
        playerId: playerId,
        nickname: normalizedNickname,
        isGuest: isGuest,
        joinedAt: finishedAtMs,
      );

      for (final MatchAnswerRecord record in records) {
        await _ensureCachedQuestion(
          txn,
          question: record.question,
          fallbackCategoryId: categoryId,
          nowMs: finishedAtMs,
        );
      }

      int? validCategoryId = categoryId;
      if (validCategoryId != null) {
        final List<Map<String, Object?>> catRows = await txn.query(
          'categories',
          columns: <String>['id'],
          where: 'id = ?',
          whereArgs: <Object?>[validCategoryId],
          limit: 1,
        );
        if (catRows.isEmpty) {
          validCategoryId = null;
        }
      }

      await txn.insert('matches', <String, Object?>{
        'id': matchId,
        'mode': mode,
        'challenge_id': challengeId,
        'category_id': validCategoryId,
        'difficulty': normalizedDifficulty,
        'question_count': records.length,
        'status': 'finished',
        'started_at': startedAtMs,
        'finished_at': finishedAtMs,
      });

      await txn.insert('match_participants', <String, Object?>{
        'id': participantId,
        'match_id': matchId,
        'player_id': playerId,
        'seat': 1,
        'display_name': normalizedNickname,
        'score': score,
        'correct_count': correctCount,
        'best_streak': bestStreak,
        'used_fifty_fifty': usedFiftyFifty ? 1 : 0,
        'used_skip': usedSkip ? 1 : 0,
      });

      final Batch answersBatch = txn.batch();
      for (int i = 0; i < records.length; i++) {
        final MatchAnswerRecord record = records[i];
        answersBatch.insert(
          'match_answers',
          record.toDbMap(
            id: '$participantId-q${i + 1}',
            participantId: participantId,
          ),
        );
      }
      await answersBatch.commit(noResult: true);

      await txn.insert('pending_scores', <String, Object?>{
        'participant_id': participantId,
        'week_key': weekKey,
        'status': 'pending',
        'attempts': 0,
        'created_at': finishedAtMs,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      return SavedMatchResult(
        matchId: matchId,
        participantId: participantId,
        weekKey: weekKey,
      );
    });
  }

  /// Finished match history for [playerId], newest first.
  Future<List<Map<String, Object?>>> getHistory(
    String playerId, {
    int limit = 50,
  }) {
    return _database.matches.findHistory(playerId, limit: limit);
  }

  /// Scores waiting to be uploaded to the leaderboard, oldest first.
  Future<List<Map<String, Object?>>> getPendingLeaderboardScores({
    int limit = 20,
  }) {
    return _database.pendingScores.findWaiting(limit: limit);
  }

  /// Computes the ISO 8601 week key in UTC, e.g. `'2026-W51'`.
  static String isoWeekKey(DateTime date) {
    final DateTime utc = date.toUtc();
    // Move to the Thursday of the same ISO week to determine the ISO week-year.
    final DateTime thursday = DateTime.utc(
      utc.year,
      utc.month,
      utc.day + (DateTime.thursday - utc.weekday),
    );
    final DateTime jan1 = DateTime.utc(thursday.year, 1, 1);
    final int dayOfYear = thursday.difference(jan1).inDays + 1;
    final int weekNumber = ((dayOfYear - 1) ~/ 7) + 1;
    final String paddedWeek = weekNumber.toString().padLeft(2, '0');
    return '${thursday.year}-W$paddedWeek';
  }

  Future<void> _ensurePlayer(
    Transaction txn, {
    required String playerId,
    required String nickname,
    required bool isGuest,
    required int joinedAt,
  }) async {
    final List<Map<String, Object?>> existing = await txn.query(
      'players',
      columns: <String>['id'],
      where: 'id = ?',
      whereArgs: <Object?>[playerId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return;
    }

    await txn.insert('players', <String, Object?>{
      'id': playerId,
      'nickname': nickname,
      'is_guest': isGuest ? 1 : 0,
      'is_remote': 0,
      'joined_at': joinedAt,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> _ensureCachedQuestion(
    Transaction txn, {
    required Question question,
    required int? fallbackCategoryId,
    required int nowMs,
  }) async {
    final List<Map<String, Object?>> existing = await txn.query(
      'cached_questions',
      columns: <String>['id'],
      where: 'id = ?',
      whereArgs: <Object?>[question.id],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return;
    }

    final int catId = await _ensureCategory(
      txn,
      name: question.category.trim().isEmpty ? 'General' : question.category,
      preferredId: fallbackCategoryId,
      nowMs: nowMs,
    );

    final String type = question.type == 'boolean' ? 'boolean' : 'multiple';
    final String difficulty =
        _normalizeDifficulty(question.difficulty) ?? 'medium';

    await txn.insert('cached_questions', <String, Object?>{
      'id': question.id,
      'type': type,
      'category_id': catId,
      'difficulty': difficulty,
      'question': question.question,
      'correct_answer': question.correctAnswer,
      'incorrect_answers': jsonEncode(question.incorrectAnswers),
      'used_at': nowMs,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<int> _ensureCategory(
    Transaction txn, {
    required String name,
    required int? preferredId,
    required int nowMs,
  }) async {
    final List<Map<String, Object?>> byName = await txn.query(
      'categories',
      columns: <String>['id'],
      where: 'name = ?',
      whereArgs: <Object?>[name],
      limit: 1,
    );
    if (byName.isNotEmpty) {
      return (byName.first['id']! as num).toInt();
    }

    if (preferredId != null) {
      final List<Map<String, Object?>> byId = await txn.query(
        'categories',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: <Object?>[preferredId],
        limit: 1,
      );
      if (byId.isNotEmpty) {
        return (byId.first['id']! as num).toInt();
      }
      await txn.insert('categories', <String, Object?>{
        'id': preferredId,
        'name': name,
        'last_updated': nowMs,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      return preferredId;
    }

    // Allocate an unused local category id above Open Trivia DB's range.
    final List<Map<String, Object?>> maxRow = await txn.rawQuery(
      'SELECT COALESCE(MAX(id), 1000) AS max_id FROM categories',
    );
    final int nextId = (maxRow.first['max_id']! as num).toInt() + 1;
    await txn.insert('categories', <String, Object?>{
      'id': nextId,
      'name': name,
      'last_updated': nowMs,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    return nextId;
  }

  static String _normalizeNickname(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.length < 3) {
      return 'Player';
    }
    if (trimmed.length > 15) {
      return trimmed.substring(0, 15);
    }
    return trimmed;
  }

  static String? _normalizeDifficulty(String? raw) {
    return switch (raw?.toLowerCase()) {
      'easy' => 'easy',
      'medium' => 'medium',
      'hard' => 'hard',
      _ => null,
    };
  }
}
