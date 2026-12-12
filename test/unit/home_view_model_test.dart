import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/repositories/home_repository.dart';
import 'package:quizrena/viewmodels/home_view_model.dart';

class FakeHomeRepository implements HomeRepository {
  List<DateTime> days = <DateTime>[];
  int? dailyScore;
  bool fails = false;

  @override
  Future<List<DateTime>> getPlayedDays({String? playerId}) async {
    if (fails) {
      throw StateError('The database is locked');
    }
    return days;
  }

  @override
  Future<int?> getDailyScore(DateTime today) async => dailyScore;
}

void main() {
  late FakeHomeRepository repository;
  late HomeViewModel viewModel;

  setUp(() {
    repository = FakeHomeRepository();
    viewModel = HomeViewModel(
      repository: repository,
      now: () => DateTime(2026, 12, 12, 20),
    );
  });

  tearDown(() => viewModel.dispose());

  test('first day: played today gives a streak of 1', () async {
    repository.days = <DateTime>[DateTime(2026, 12, 12, 9)];

    await viewModel.load();

    expect(viewModel.streak, 1);
    expect(viewModel.isLoading, isFalse);
  });

  test('played today and yesterday gives a streak of 2', () async {
    repository.days = <DateTime>[
      DateTime(2026, 12, 12),
      DateTime(2026, 12, 11),
    ];

    await viewModel.load();

    expect(viewModel.streak, 2);
  });

  test('missed a day: the streak starts again', () async {
    repository.days = <DateTime>[
      DateTime(2026, 12, 12),
      DateTime(2026, 12, 10),
    ];

    await viewModel.load();

    expect(viewModel.streak, 1);
  });

  test('streak updates after a game is played', () async {
    await viewModel.load();
    expect(viewModel.streak, 0);

    // The player finishes a game, so a match is saved for today
    repository.days = <DateTime>[DateTime(2026, 12, 12)];
    await viewModel.load();

    expect(viewModel.streak, 1);
  });

  test('daily challenge: not played, then played with a score', () async {
    await viewModel.load();
    expect(viewModel.todayDailyScore, isNull);

    repository.dailyScore = 120;
    await viewModel.load();

    expect(viewModel.todayDailyScore, 120);
  });

  test('listeners are told when loading starts and ends', () async {
    int calls = 0;
    viewModel.addListener(() => calls++);

    await viewModel.load();

    expect(calls, 2);
  });

  test('a database error leaves zero and stops loading', () async {
    repository.fails = true;

    await viewModel.load();

    expect(viewModel.streak, 0);
    expect(viewModel.todayDailyScore, isNull);
    expect(viewModel.isLoading, isFalse);
  });

  test('without a repository the streak is 0', () async {
    final HomeViewModel empty = HomeViewModel(repository: null);

    await empty.load();

    expect(empty.streak, 0);
    expect(empty.isLoading, isFalse);
    empty.dispose();
  });
}
