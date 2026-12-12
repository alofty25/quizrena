import '../datasources/local/app_database.dart';

/// What the Home screen shows, read from the matches saved on the device.
class HomeRepository {
  HomeRepository({required this._database});

  final AppDatabase _database;

  /// Every day with at least one finished match, newest first.
  Future<List<DateTime>> getPlayedDays({String? playerId}) async {
    final List<String> days = await _database.matches.findPlayedDays(
      playerId: playerId,
    );
    return <DateTime>[for (final String day in days) DateTime.parse(day)];
  }

  /// Today's daily challenge score, or null if it was not played yet.
  Future<int?> getDailyScore(DateTime today) {
    return _database.matches.findDailyScore(dailyKey(today));
  }

  /// The 'YYYY-MM-DD' key the database uses for a daily challenge.
  static String dailyKey(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
