import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/models/profile_stats.dart';

MatchSummary summary(String mode, {String? category}) {
  return MatchSummary(
    matchId: 'm1',
    participantId: 'p1',
    mode: mode,
    category: category,
    score: 70,
    correctCount: 7,
    questionCount: 10,
    finishedAt: DateTime(2026, 12, 10, 9),
  );
}

void main() {
  group('percent', () {
    test('rounds to a whole number', () {
      expect(
        const CategoryAccuracy(
          category: 'Science',
          correct: 1,
          total: 3,
        ).percent,
        33,
      );
      expect(
        const CategoryAccuracy(
          category: 'Science',
          correct: 2,
          total: 3,
        ).percent,
        67,
      );
    });

    test('is 100 when every answer is correct', () {
      expect(
        const CategoryAccuracy(
          category: 'Science',
          correct: 5,
          total: 5,
        ).percent,
        100,
      );
    });

    test('is 0 when nothing was answered', () {
      expect(
        const CategoryAccuracy(
          category: 'Science',
          correct: 0,
          total: 0,
        ).percent,
        0,
      );
    });

    test('works for a match point too', () {
      final AccuracyPoint point = AccuracyPoint(
        finishedAt: DateTime(2026, 12, 10),
        correct: 8,
        total: 10,
      );
      expect(point.percent, 80);
    });
  });

  group('MatchSummary title', () {
    test('mode and category', () {
      expect(summary('solo', category: 'Science').title, 'Solo · Science');
    });

    test('mode only when there is no category', () {
      expect(summary('pass_and_play').title, 'Pass & Play');
      expect(summary('challenge').title, 'Challenge');
    });

    test('an unknown mode is shown as it is', () {
      expect(summary('arena').title, 'arena');
    });
  });
  test('dateLabel is day/month/year', () {
    expect(summary('solo').dateLabel, '10/12/2026');
  });
}
