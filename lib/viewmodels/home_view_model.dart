import 'package:flutter/foundation.dart';
import 'package:quizrena/core/game/streak_calculator.dart';
import 'package:quizrena/data/repositories/home_repository.dart';

/// What the Home screen shows: the current streak and today's daily status.
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._repository, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  // Null in tests and previews that have no database
  final HomeRepository? _repository;
  final DateTime Function() _now;

  int _streak = 0;
  int? _todayDailyScore;
  bool _isLoading = true;
  bool _disposed = false;

  /// Consecutive days played.
  int get streak => _streak;

  /// Score of today's daily challenge, or null if it was not played yet.
  int? get todayDailyScore => _todayDailyScore;

  bool get isLoading => _isLoading;

  Future<void> load() async {
    final HomeRepository? repository = _repository;
    if (repository == null) {
      _isLoading = false;
      _notify();
      return;
    }

    _isLoading = true;
    _notify();

    try {
      final DateTime today = _now();
      final List<DateTime> days = await repository.getPlayedDays();
      _streak = StreakCalculator.calculate(days, today);
      _todayDailyScore = await repository.getDailyScore(today);
    } catch (_) {
      // The database can be locked while the app is in the background.
      // Show zero until the next load (error states come in the UX polish task).
      _streak = 0;
      _todayDailyScore = null;
    }

    _isLoading = false;
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // The screen can close while a load is still running
  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }
}