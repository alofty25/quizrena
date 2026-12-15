import 'dart:async';

import 'package:quizrena/core/errors/sync_exception.dart';
import 'package:quizrena/core/services/connectivity_service.dart';
import 'package:quizrena/data/datasources/firebase/score_remote_data_source.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/models/score_upload.dart';

/// Firestore in memory, with the same rules as the real upload.
class FakeScoreRemote implements ScoreRemoteDataSource {
  final Map<String, ScoreUpload> scores = {};
  final Map<String, ScoreUpload> weekly = {};

  /// Every try, also the failed ones.
  final List<String> tried = [];

  bool reachable = true;

  /// Scores the server refuses.
  final Set<String> refused = {};

  /// When set, uploads wait for it.
  Completer<void>? gate;

  @override
  Future<void> upload(ScoreUpload score) async {
    tried.add(score.participantId);
    await gate?.future;
    if (!reachable) {
      throw const SyncConnectionException('unavailable');
    }
    if (refused.contains(score.participantId)) {
      throw StateError('permission-denied');
    }
    if (scores.containsKey(score.participantId)) {
      return;
    }
    scores[score.participantId] = score;
    if (score.beats(weekly[score.weeklyId]?.score)) {
      weekly[score.weeklyId] = score;
    }
  }
}

class FakeConnectivity implements ConnectivityService {
  FakeConnectivity({this.online = true});

  bool online;
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  void change(bool value) {
    online = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => online;

  @override
  Stream<bool> get onlineChanges => _changes.stream;
}

/// Adds a finished solo match and its queued score.
Future<void> queueScore(
  AppDatabase database,
  String id, {
  String playerId = 'uid-1',
  bool isGuest = false,
  int score = 500,
  int createdAt = 1000,
}) async {
  if (await database.players.findById(playerId) == null) {
    await database.db.insert('players', <String, Object?>{
      'id': playerId,
      // Local registered nicknames are unique
      'nickname': 'P $playerId',
      'is_guest': isGuest ? 1 : 0,
      'joined_at': 1,
    });
  }
  await database.db.insert('matches', <String, Object?>{
    'id': 'match-$id',
    'mode': 'solo',
    'difficulty': 'medium',
    'question_count': 5,
    'status': 'finished',
    'started_at': 1,
    'finished_at': createdAt,
  });
  await database.db.insert('match_participants', <String, Object?>{
    'id': id,
    'match_id': 'match-$id',
    'player_id': playerId,
    'seat': 1,
    'display_name': 'mona@example.c',
    'score': score,
    'correct_count': 4,
    'best_streak': 4,
  });
  await database.pendingScores.enqueue(<String, Object?>{
    'participant_id': id,
    'week_key': '2026-W51',
    'created_at': createdAt,
  });
}
