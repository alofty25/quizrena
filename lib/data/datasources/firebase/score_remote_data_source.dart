import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/sync_exception.dart';
import '../../models/score_upload.dart';

/// Where finished scores are sent. An interface, so tests need no Firestore.
abstract class ScoreRemoteDataSource {
  /// Uploads [score]. Safe to repeat: a score that is already there is left
  /// as it is. Throws [SyncConnectionException] when the server is out of
  /// reach.
  Future<void> upload(ScoreUpload score);
}

class FirestoreScoreDataSource implements ScoreRemoteDataSource {
  FirestoreScoreDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  static const String globalScores = 'global_scores';
  static const String scores = 'scores';
  static const String weeklyScores = 'weekly_scores';
  static const String challenges = 'challenges';
  static const String results = 'results';
  static const Duration timeout = Duration(seconds: 15);

  static const Set<String> _connectionCodes = {
    'unavailable',
    'deadline-exceeded',
  };

  @override
  Future<void> upload(ScoreUpload score) async {
    final String? challengeId = score.challengeId;
    try {
      // A transaction needs the server: it fails offline instead of waiting
      // in Firestore's own cache
      await _firestore
          .runTransaction<void>(
            (Transaction transaction) => challengeId == null
                ? _saveScore(transaction, score)
                : _saveChallengeResult(transaction, score, challengeId),
            timeout: timeout,
          )
          // In case the plugin itself never answers
          .timeout(timeout + const Duration(seconds: 5));
    } on TimeoutException {
      throw const SyncConnectionException('timeout');
    } on FirebaseException catch (error) {
      if (_connectionCodes.contains(error.code)) {
        throw SyncConnectionException(error.code);
      }
      rethrow;
    }
  }

  /// Writes the match, lifetime total, and weekly best atomically.
  Future<void> _saveScore(Transaction transaction, ScoreUpload score) async {
    final DocumentReference<Map<String, dynamic>> scoreRef = _firestore
        .collection(scores)
        .doc(score.participantId);
    final DocumentReference<Map<String, dynamic>> globalRef = _firestore
        .collection(globalScores)
        .doc(score.uid);
    final DocumentReference<Map<String, dynamic>> weeklyRef = _firestore
        .collection(weeklyScores)
        .doc(score.weeklyId);

    final DocumentSnapshot<Map<String, dynamic>> saved = await transaction.get(
      scoreRef,
    );
    if (saved.exists) {
      if (saved.data()?['uid'] != score.uid) {
        throw StateError('score-id-taken');
      }
      // An earlier try arrived, only its answer got lost
      return;
    }
    final DocumentSnapshot<Map<String, dynamic>> global = await transaction
        .get(globalRef);
    final int previousTotal =
        (global.data()?['score'] as num?)?.toInt() ?? 0;
    final DocumentSnapshot<Map<String, dynamic>> weekly = await transaction.get(
      weeklyRef,
    );
    final num? best = weekly.data()?['score'] as num?;

    transaction.set(scoreRef, <String, Object?>{
      'uid': score.uid,
      'nickname': score.nickname,
      'score': score.score,
      'correctCount': score.correctCount,
      'questionCount': score.questionCount,
      'categoryId': score.categoryId,
      'difficulty': score.difficulty,
      'weekKey': score.weekKey,
      'finishedAt': Timestamp.fromDate(score.finishedAt),
    });
    transaction.set(globalRef, <String, Object?>{
      'uid': score.uid,
      'nickname': score.nickname,
      'score': previousTotal + score.score,
      'updatedAt': Timestamp.fromDate(score.finishedAt),
    });
    if (score.beats(best?.toInt())) {
      transaction.set(weeklyRef, <String, Object?>{
        'uid': score.uid,
        'nickname': score.nickname,
        'score': score.score,
        'weekKey': score.weekKey,
        'participantId': score.participantId,
        'finishedAt': Timestamp.fromDate(score.finishedAt),
      });
    }
  }

  /// One document per player, created once. If it exists, this is a retry or
  /// a later attempt, for example on a second phone: the first one stays.
  Future<void> _saveChallengeResult(
    Transaction transaction,
    ScoreUpload score,
    String challengeId,
  ) async {
    final DocumentReference<Map<String, dynamic>> resultRef = _firestore
        .collection(challenges)
        .doc(challengeId)
        .collection(results)
        .doc(score.uid);

    if ((await transaction.get(resultRef)).exists) {
      return;
    }
    transaction.set(resultRef, <String, Object?>{
      'uid': score.uid,
      'nickname': score.nickname,
      'score': score.score,
      'correctCount': score.correctCount,
      'questionCount': score.questionCount,
      'participantId': score.participantId,
      'finishedAt': Timestamp.fromDate(score.finishedAt),
    });
  }
}
