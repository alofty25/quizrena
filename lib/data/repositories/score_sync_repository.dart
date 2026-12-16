import 'package:flutter/foundation.dart';

import '../../core/errors/sync_exception.dart';
import '../datasources/firebase/score_remote_data_source.dart';
import '../datasources/local/app_database.dart';
import '../models/score_upload.dart';

/// Uploads the scores queued in `pending_scores`, oldest first.
///
/// A failed score stays in the queue and is tried again after a wait that
/// doubles each time, from [firstDelay] up to [maxDelay].
class ScoreSyncRepository {
  ScoreSyncRepository({
    required this._database,
    required this._remote,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final ScoreRemoteDataSource _remote;
  final DateTime Function() _clock;

  static const Duration firstDelay = Duration(seconds: 30);
  static const Duration maxDelay = Duration(minutes: 15);

  /// Shown on the leaderboard for accounts without a usable nickname.
  static const String unknownPlayer = 'Player';

  /// Completes when the database is done opening or closing, see
  /// DatabaseLifecycle.
  Future<void> ready() => _database.settled;

  Future<int> countWaiting(String uid) {
    return _database.pendingScores.countWaitingFor(uid);
  }

  /// How long until a score may be tried: zero when one is due now, null
  /// when nothing is waiting.
  Future<Duration?> timeUntilNext(String uid) async {
    Duration? shortest;
    for (final Map<String, Object?> row
        in await _database.pendingScores.findWaitingFor(uid)) {
      final Duration wait = _waitFor(row);
      if (shortest == null || wait < shortest) {
        shortest = wait;
      }
    }
    return shortest;
  }

  /// Tries every score of [uid] that is due, or all of them with
  /// [ignoreWait]. Stops at the first connection error, since the others
  /// would fail too.
  Future<void> uploadWaiting(
    String uid, {
    String? nickname,
    bool ignoreWait = false,
  }) async {
    final String publicName = publicNickname(nickname);
    for (final Map<String, Object?> row
        in await _database.pendingScores.findWaitingFor(uid)) {
      if (!ignoreWait && _waitFor(row) > Duration.zero) {
        continue;
      }
      final ScoreUpload score = _toUpload(row, uid, publicName);

      Object? failure;
      try {
        await _remote.upload(score);
      } on Object catch (error) {
        failure = error;
        debugPrint('Score upload failed: $error');
      }

      final int now = _clock().millisecondsSinceEpoch;
      if (failure == null) {
        await _database.pendingScores.markSubmitted(score.participantId, now);
        continue;
      }
      await _database.pendingScores.markFailed(
        score.participantId,
        now,
        '$failure',
      );
      if (failure is SyncConnectionException) {
        return;
      }
    }
  }

  /// The wait after [attempts] failed tries: 30 s, 1 min, 2 min ... 15 min.
  static Duration delayAfter(int attempts) {
    Duration delay = firstDelay;
    for (int i = 1; i < attempts && delay < maxDelay; i++) {
      delay *= 2;
    }
    return delay < maxDelay ? delay : maxDelay;
  }

  /// [nickname] if it follows the 3-15 characters rule, shortened if it is
  /// too long. Never the email: the leaderboard is public.
  static String publicNickname(String? nickname) {
    final String name = nickname?.trim() ?? '';
    if (name.length < 3) {
      return unknownPlayer;
    }
    return name.length > 15 ? name.substring(0, 15) : name;
  }

  Duration _waitFor(Map<String, Object?> row) {
    final int? lastAttempt = row['last_attempt_at'] as int?;
    if (lastAttempt == null) {
      return Duration.zero;
    }
    final Duration passed = Duration(
      milliseconds: _clock().millisecondsSinceEpoch - lastAttempt,
    );
    final Duration left = delayAfter(row['attempts']! as int) - passed;
    // passed is negative if the phone's clock was set back
    return left.isNegative || passed.isNegative ? Duration.zero : left;
  }

  static ScoreUpload _toUpload(
    Map<String, Object?> row,
    String uid,
    String nickname,
  ) {
    return ScoreUpload(
      participantId: row['participant_id']! as String,
      uid: uid,
      nickname: nickname,
      score: row['score']! as int,
      correctCount: row['correct_count']! as int,
      questionCount: row['question_count']! as int,
      weekKey: row['week_key']! as String,
      finishedAt: DateTime.fromMillisecondsSinceEpoch(
        row['finished_at']! as int,
        isUtc: true,
      ),
      challengeId: row['challenge_id'] as String?,
      categoryId: row['category_id'] as int?,
      difficulty: row['difficulty'] as String?,
    );
  }
}
