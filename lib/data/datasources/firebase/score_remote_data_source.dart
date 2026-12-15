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

  static const String scores = 'scores';
  static const String weeklyScores = 'weekly_scores';
  static const Duration timeout = Duration(seconds: 15);

  static const Set<String> _connectionCodes = {
    'unavailable',
    'deadline-exceeded',
  };

  /// Both documents are written in one transaction, so there is never a
  /// score without its weekly best. A transaction also needs the server: it
  /// fails offline instead of waiting in Firestore's own cache.
  @override
  Future<void> upload(ScoreUpload score) async {
    final DocumentReference<Map<String, dynamic>> scoreRef = _firestore
        .collection(scores)
        .doc(score.participantId);
    final DocumentReference<Map<String, dynamic>> weeklyRef = _firestore
        .collection(weeklyScores)
        .doc(score.weeklyId);

    try {
      await _firestore
          .runTransaction<void>((Transaction transaction) async {
            final DocumentSnapshot<Map<String, dynamic>> saved =
                await transaction.get(scoreRef);
            if (saved.exists) {
              if (saved.data()?['uid'] != score.uid) {
                throw StateError('score-id-taken');
              }
              // An earlier try arrived, only its answer got lost
              return;
            }
            final DocumentSnapshot<Map<String, dynamic>> weekly =
                await transaction.get(weeklyRef);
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
          }, timeout: timeout)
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
}
