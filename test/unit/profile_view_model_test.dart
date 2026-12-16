import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/profile_stats.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';
import 'package:quizrena/viewmodels/profile_view_model.dart';

class FakeProfileRepository implements ProfileRepository {
  List<CategoryAccuracy> categories = <CategoryAccuracy>[];
  List<AccuracyPoint> recent = <AccuracyPoint>[];
  List<MatchSummary> history = <MatchSummary>[];
  bool fails = false;

  @override
  Future<List<CategoryAccuracy>> getCategoryAccuracy({String? playerId}) async {
    if (fails) {
      throw StateError('The database is locked');
    }
    return categories;
  }

  @override
  Future<List<AccuracyPoint>> getRecentAccuracy({String? playerId}) async {
    return recent;
  }

  @override
  Future<List<MatchSummary>> getHistory({String? playerId}) async {
    return history;
  }

  @override
  Future<List<MatchAnswerRecord>> getReview(String participantId) async {
    return <MatchAnswerRecord>[];
  }

  @override
  Future<void> createProfile({
    required String uid,
    required String nickname,
  }) async {}
}

MatchSummary summary(String id) {
  return MatchSummary(
    matchId: id,
    participantId: 'p-$id',
    mode: 'solo',
    category: 'Science',
    score: 70,
    correctCount: 7,
    questionCount: 10,
    finishedAt: DateTime(2026, 12, 10, 9),
  );
}

void main() {
  late FakeProfileRepository repository;
  late ProfileViewModel viewModel;

  setUp(() {
    repository = FakeProfileRepository();
    viewModel = ProfileViewModel(repository: repository);
  });

  tearDown(() => viewModel.dispose());

  test('loads the charts and the history', () async {
    repository.categories = <CategoryAccuracy>[
      const CategoryAccuracy(category: 'Science', correct: 1, total: 2),
    ];
    repository.recent = <AccuracyPoint>[
      AccuracyPoint(finishedAt: DateTime(2026, 12, 10), correct: 8, total: 10),
    ];
    repository.history = <MatchSummary>[summary('m1')];

    await viewModel.load();

    expect(viewModel.categories.single.percent, 50);
    expect(viewModel.recent.single.percent, 80);
    expect(viewModel.history.single.matchId, 'm1');
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.hasError, isFalse);
  });

  test('no matches gives empty lists and stops loading', () async {
    await viewModel.load();

    expect(viewModel.categories, isEmpty);
    expect(viewModel.recent, isEmpty);
    expect(viewModel.history, isEmpty);
    expect(viewModel.isLoading, isFalse);
  });

  test('history updates after a game is played', () async {
    await viewModel.load();
    expect(viewModel.history, isEmpty);

    // The player finishes a game, so a match is saved
    repository.history = <MatchSummary>[summary('m1')];
    await viewModel.load();

    expect(viewModel.history, hasLength(1));
  });

  test('a database error shows the error state, then recovers', () async {
    repository.fails = true;
    await viewModel.load();

    expect(viewModel.hasError, isTrue);
    expect(viewModel.history, isEmpty);
    expect(viewModel.isLoading, isFalse);

    repository.fails = false;
    await viewModel.load();

    expect(viewModel.hasError, isFalse);
  });

  test('listeners are told when loading starts and ends', () async {
    int calls = 0;
    viewModel.addListener(() => calls++);

    await viewModel.load();

    expect(calls, 2);
  });

  test('without a repository there is nothing to show', () async {
    final ProfileViewModel empty = ProfileViewModel(repository: null);

    await empty.load();

    expect(empty.history, isEmpty);
    expect(empty.isLoading, isFalse);
    empty.dispose();
  });
}
