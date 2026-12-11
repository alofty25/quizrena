import '../../core/game/adaptive_difficulty.dart';
import '../datasources/local/app_database.dart';

/// Suggests the next difficulty from the rounds saved on the device.
class DifficultyRepository {
  DifficultyRepository({
    required this._database,
    this._rule = const AdaptiveDifficulty(),
  });

  final AppDatabase _database;
  final AdaptiveDifficulty _rule;

  Future<DifficultyDecision> suggest({String? playerId}) async {
    final List<Map<String, Object?>> rows = await _database.participants
        .findRecentRounds(playerId: playerId);
    return _rule.next([
      for (final Map<String, Object?> row in rows)
        RoundResult(
          difficulty: row['difficulty']! as String,
          correct: (row['correct']! as num).toInt(),
          total: (row['total']! as num).toInt(),
          averageTimeMs: (row['average_time_ms']! as num).toDouble(),
        ),
    ]);
  }
}
