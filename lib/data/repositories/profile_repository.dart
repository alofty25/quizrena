import '../datasources/local/app_database.dart';
import '../models/profile_stats.dart';

/// What the Profile tab shows, read from the matches saved on the device.
class ProfileRepository {
  ProfileRepository({required this._database});

  final AppDatabase _database;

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

  /// Accuracy of the latest matches, oldest first, so a chart reads from
  /// left to right.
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

  DateTime _toDate(Object? milliseconds) {
    return DateTime.fromMillisecondsSinceEpoch((milliseconds! as num).toInt());
  }
}
