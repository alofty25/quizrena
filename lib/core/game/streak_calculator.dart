/// Counts consecutive days played, ending today (or yesterday, if the player
/// has not played yet today).
class StreakCalculator {
  const StreakCalculator._();

  // [today] is passed in (not DateTime.now()) so tests can pick the day
  static int calculate(List<DateTime> playedDates, DateTime today) {
    final Set<DateTime> days = {
      for (final DateTime date in playedDates)
        DateTime(date.year, date.month, date.day),
    };

    DateTime day = DateTime(today.year, today.month, today.day);

    // Not played today yet: the streak is still alive from yesterday
    if (!days.contains(day)) {
      day = DateTime(day.year, day.month, day.day - 1);
    }

    int streak = 0;
    while (days.contains(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }
}
