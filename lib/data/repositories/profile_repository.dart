import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:quizrena/data/datasources/firebase/profile_remote_data_source.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/models/question_model.dart';

class ProfileRepository {
  ProfileRepository({required this._database, required this._remote});

  final AppDatabase _database;
  final FirestoreDataSource _remote;

  Future<void> createProfile({
    required String uid,
    required String nickname,
  }) async {
    final cleanNickname = nickname.trim().toLowerCase();
    final nicknameRef = _remote.nicknames.doc(cleanNickname);
    final profileRef = _remote.profiles.doc(uid);

    await _remote.firestore.runTransaction<void>((transaction) async {
      final reservation = await transaction.get(nicknameRef);

      if (reservation.exists) {
        throw const NicknameTakenException();
      }

      transaction.set(nicknameRef, <String, Object?>{
        'uid': uid,
        'nickname': cleanNickname,
      });

      transaction.set(profileRef, <String, Object?>{
        'uid': uid,
        'nickname': cleanNickname,
        'createdAt': FieldValue.serverTimestamp(),
        'statsSummary': <String, int>{
          'gamesPlayed': 0,
          'wins': 0,
          'bestScore': 0,
        },
      });
    });

    await _cachePlayerLocally(uid: uid, nickname: cleanNickname);
  }

  Future<void> _cachePlayerLocally({
    required String uid,
    required String nickname,
  }) async {
    final existingPlayer = await _database.players.findById(uid);

    if (existingPlayer == null) {
      await _database.players.insert(<String, Object?>{
        'id': uid,
        'nickname': nickname,
        'is_guest': 0,
        'is_remote': 0,
        'joined_at': DateTime.now().millisecondsSinceEpoch,
      });
      return;
    }

    await _database.players.update(uid, <String, Object?>{
      'nickname': nickname,
      'is_guest': 0,
      'is_remote': 0,
    });
  }

  /// Accuracy per category, the most played category first.
  Future<List<CategoryAccuracy>> getCategoryAccuracy({String? playerId}) async {
    final List<Map<String, Object?>> rows = await _database.answers
        .findCategoryAccuracy(playerId: playerId);
    return <CategoryAccuracy>[
      for (final Map<String, Object?> row in rows)
        CategoryAccuracy(
          category: row['category']! as String,
          correct: (row['correct']! as num).toInt(),
          total: (row['total']! as num).toInt(),
        ),
    ];
  }

  /// Accuracy of the latest matches, oldest first, so a chart reads left to right.
  Future<List<AccuracyPoint>> getRecentAccuracy({String? playerId}) async {
    final List<Map<String, Object?>> rows = await _database.participants
        .findRecentAccuracy(playerId: playerId);
    return <AccuracyPoint>[
      for (final Map<String, Object?> row in rows.reversed)
        AccuracyPoint(
          finishedAt: _toDate(row['finished_at']),
          correct: (row['correct']! as num).toInt(),
          total: (row['total']! as num).toInt(),
        ),
    ];
  }

  /// Finished matches, newest first.
  Future<List<MatchSummary>> getHistory({String? playerId}) async {
    final List<Map<String, Object?>> rows = await _database.matches
        .findHistoryItems(playerId: playerId);
    return <MatchSummary>[
      for (final Map<String, Object?> row in rows)
        MatchSummary(
          matchId: row['match_id']! as String,
          participantId: row['participant_id']! as String,
          mode: row['mode']! as String,
          category: row['category'] as String?,
          score: (row['score']! as num).toInt(),
          correctCount: (row['correct_count']! as num).toInt(),
          questionCount: (row['question_count']! as num).toInt(),
          finishedAt: _toDate(row['finished_at']),
        ),
    ];
  }

  /// The answers of one match, in question order, for the review screen.
  Future<List<MatchAnswerRecord>> getReview(String participantId) async {
    final List<Map<String, Object?>> rows = await _database.answers.findReview(
      participantId,
    );
    return <MatchAnswerRecord>[
      for (final Map<String, Object?> row in rows) _toRecord(row),
    ];
  }

  MatchAnswerRecord _toRecord(Map<String, Object?> row) {
    final String correct = row['correct_answer']! as String;
    final List<String> incorrect = List<String>.from(
      jsonDecode(row['incorrect_answers']! as String) as List<dynamic>,
    );
    final Question question = Question.fromMap(<String, dynamic>{
      'id': row['question_id'],
      'category': (row['category'] as String?) ?? 'Custom pack',
      'type': row['type'],
      'difficulty': row['difficulty'],
      'question': row['question'],
      'correct_answer': correct,
      'incorrect_answers': row['incorrect_answers'],
      'options': jsonEncode(<String>[...incorrect, correct]),
    });

    return MatchAnswerRecord(
      questionId: row['question_id']! as String,
      question: question,
      questionNumber: (row['question_number']! as num).toInt(),
      chosenAnswer: row['chosen_answer'] as String?,
      isCorrect: (row['is_correct']! as num).toInt() == 1,
      timeTakenSeconds: ((row['time_taken_ms']! as num) / 1000).round(),
      // The database does not store points or lifelines per question
      pointsEarned: 0,
      wasSkipped: false,
    );
  }

  DateTime _toDate(Object? milliseconds) {
    return DateTime.fromMillisecondsSinceEpoch((milliseconds! as num).toInt());
  }
}

class NicknameTakenException implements Exception {
  const NicknameTakenException();
}
