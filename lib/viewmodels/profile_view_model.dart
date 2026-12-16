import 'package:flutter/foundation.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';

/// What the Profile tab shows: the accuracy charts and the match history.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({required this._repository});

  // Null in tests and previews that have no database
  final ProfileRepository? _repository;

  List<CategoryAccuracy> _categories = const <CategoryAccuracy>[];
  List<AccuracyPoint> _recent = const <AccuracyPoint>[];
  List<MatchSummary> _history = const <MatchSummary>[];
  bool _isLoading = true;
  bool _hasError = false;
  bool _disposed = false;

  List<CategoryAccuracy> get categories => _categories;
  List<AccuracyPoint> get recent => _recent;
  List<MatchSummary> get history => _history;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  Future<void> load() async {
    final ProfileRepository? repository = _repository;
    if (repository == null) {
      _isLoading = false;
      _notify();
      return;
    }

    _isLoading = true;
    _hasError = false;
    _notify();

    try {
      _categories = await repository.getCategoryAccuracy();
      _recent = await repository.getRecentAccuracy();
      _history = await repository.getHistory();
    } catch (_) {
      // The database can be locked while the app is in the background
      _categories = const <CategoryAccuracy>[];
      _recent = const <AccuracyPoint>[];
      _history = const <MatchSummary>[];
      _hasError = true;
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
