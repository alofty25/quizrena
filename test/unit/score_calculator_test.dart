import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/game/score_calculator.dart';
import 'package:quizrena/core/game/streak_calculator.dart';

void main() {
  const ScoreCalculator calculator = ScoreCalculator();

  group('ScoreCalculator - base points & time bonus boundaries', () {
    test('awards 100 base + 50 max time bonus when answered at 0s elapsed', () {
      final ScoreBreakdown result = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 15,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );

      expect(result.basePoints, 100);
      expect(result.timeBonus, 50);
      expect(result.streakBonus, 0);
      expect(result.totalPoints, 150);
      expect(result.newStreak, 1);
    });

    test('awards proportional rounded time bonus mid-timer', () {
      final ScoreBreakdown exactHalf = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 7.5,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );
      expect(exactHalf.timeBonus, 25);
      expect(exactHalf.totalPoints, 125);

      final ScoreBreakdown sevenOfFifteen = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 7,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );
      expect(sevenOfFifteen.timeBonus, 23);
      expect(sevenOfFifteen.totalPoints, 123);

      final ScoreBreakdown eightOfFifteen = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 8,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );
      expect(eightOfFifteen.timeBonus, 27);
      expect(eightOfFifteen.totalPoints, 127);
    });

    test('awards 0 time bonus at the deadline (remainingSeconds == 0)', () {
      final ScoreBreakdown result = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 0,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );

      expect(result.basePoints, 100);
      expect(result.timeBonus, 0);
      expect(result.streakBonus, 0);
      expect(result.totalPoints, 100);
      expect(result.newStreak, 1);
    });

    test('clamps out-of-range remainingSeconds to [0, 50]', () {
      expect(
        calculator.calculateTimeBonus(
          isCorrect: true,
          remainingSeconds: -5,
          totalQuestionSeconds: 15,
        ),
        0,
      );
      expect(
        calculator.calculateTimeBonus(
          isCorrect: true,
          remainingSeconds: 30,
          totalQuestionSeconds: 15,
        ),
        50,
      );
    });

    test('awards 0 total points for wrong answer regardless of time left', () {
      final ScoreBreakdown result = calculator.calculate(
        isCorrect: false,
        remainingSeconds: 15,
        totalQuestionSeconds: 15,
        currentStreak: 4,
      );

      expect(result.basePoints, 0);
      expect(result.timeBonus, 0);
      expect(result.streakBonus, 0);
      expect(result.totalPoints, 0);
      expect(result.newStreak, 0);
    });

    test('awards 0 total points on timeout (remainingSeconds == 0, wrong)', () {
      final ScoreBreakdown result = calculator.calculate(
        isCorrect: false,
        remainingSeconds: 0,
        totalQuestionSeconds: 15,
        currentStreak: 3,
      );

      expect(result.totalPoints, 0);
      expect(result.newStreak, 0);
    });

    test('rejects invalid totalQuestionSeconds and negative streak', () {
      expect(
        () => calculator.calculate(
          isCorrect: true,
          remainingSeconds: 10,
          totalQuestionSeconds: 0,
          currentStreak: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => calculator.calculate(
          isCorrect: true,
          remainingSeconds: 10,
          totalQuestionSeconds: -5,
          currentStreak: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => calculator.calculate(
          isCorrect: true,
          remainingSeconds: 10,
          totalQuestionSeconds: 15,
          currentStreak: -1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('ScoreCalculator - streak growth, cap, and resets', () {
    test(
      'increments streak bonus by +20 per consecutive correct up to +100',
      () {
        final List<int> expectedBonuses = <int>[
          0,
          20,
          40,
          60,
          80,
          100,
          100,
          100,
        ];

        int streak = 0;
        for (int i = 0; i < expectedBonuses.length; i++) {
          final ScoreBreakdown result = calculator.calculate(
            isCorrect: true,
            remainingSeconds: 15,
            totalQuestionSeconds: 15,
            currentStreak: streak,
          );
          streak = result.newStreak;

          expect(result.newStreak, i + 1);
          expect(result.streakBonus, expectedBonuses[i]);
          expect(result.totalPoints, 150 + expectedBonuses[i]);
        }
      },
    );

    test('matches worked examples documented in docs/scoring_rules.md', () {
      // Example 1: Fast Streak
      final ScoreBreakdown q1 = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 15,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );
      expect(q1.totalPoints, 150);

      final ScoreBreakdown q2 = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 12,
        totalQuestionSeconds: 15,
        currentStreak: q1.newStreak,
      );
      expect(q2.totalPoints, 160);

      final ScoreBreakdown q3 = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 13,
        totalQuestionSeconds: 15,
        currentStreak: q2.newStreak,
      );
      expect(q3.totalPoints, 183);
      expect(q1.totalPoints + q2.totalPoints + q3.totalPoints, 493);

      // Example 2: Slow Correct Answers
      final ScoreBreakdown slow1 = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 7,
        totalQuestionSeconds: 15,
        currentStreak: 0,
      );
      expect(slow1.totalPoints, 123);

      final ScoreBreakdown slow2 = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 0,
        totalQuestionSeconds: 15,
        currentStreak: slow1.newStreak,
      );
      expect(slow2.totalPoints, 120);
      expect(slow1.totalPoints + slow2.totalPoints, 243);

      // Example 3: Reset on wrong answer
      final ScoreBreakdown q4 = calculator.calculate(
        isCorrect: false,
        remainingSeconds: 11,
        totalQuestionSeconds: 15,
        currentStreak: q3.newStreak,
      );
      expect(q4.totalPoints, 0);
      expect(q4.newStreak, 0);

      final ScoreBreakdown q5 = calculator.calculate(
        isCorrect: true,
        remainingSeconds: 9,
        totalQuestionSeconds: 15,
        currentStreak: q4.newStreak,
      );
      expect(q5.totalPoints, 130);
      expect(q5.newStreak, 1);
    });

    test(
      'computes time bonus proportionally for custom question durations and returns 0 when wrong',
      () {
        expect(
          calculator.calculateTimeBonus(
            isCorrect: true,
            remainingSeconds: 5,
            totalQuestionSeconds: 10,
          ),
          25,
        );
        expect(
          calculator.calculateTimeBonus(
            isCorrect: true,
            remainingSeconds: 15,
            totalQuestionSeconds: 20,
          ),
          38,
        );
        expect(
          calculator.calculateTimeBonus(
            isCorrect: true,
            remainingSeconds: 10,
            totalQuestionSeconds: 30,
          ),
          17,
        );
        expect(
          calculator.calculateTimeBonus(
            isCorrect: false,
            remainingSeconds: 10,
            totalQuestionSeconds: 10,
          ),
          0,
        );
      },
    );

    test(
      'calculateStreakBonus handles wrong answers, caps at 100, and rejects negative values',
      () {
        expect(
          calculator.calculateStreakBonus(
            isCorrect: false,
            streakAfterAnswer: 5,
          ),
          0,
        );
        expect(
          calculator.calculateStreakBonus(
            isCorrect: true,
            streakAfterAnswer: 1,
          ),
          0,
        );
        expect(
          calculator.calculateStreakBonus(
            isCorrect: true,
            streakAfterAnswer: 4,
          ),
          60,
        );
        expect(
          calculator.calculateStreakBonus(
            isCorrect: true,
            streakAfterAnswer: 12,
          ),
          100,
        );
        expect(
          () => calculator.calculateStreakBonus(
            isCorrect: true,
            streakAfterAnswer: -1,
          ),
          throwsArgumentError,
        );
      },
    );

    test('ScoreBreakdown supports value equality, hashCode, and toString', () {
      const ScoreBreakdown a = ScoreBreakdown(
        basePoints: 100,
        timeBonus: 40,
        streakBonus: 20,
        newStreak: 2,
      );
      const ScoreBreakdown b = ScoreBreakdown(
        basePoints: 100,
        timeBonus: 40,
        streakBonus: 20,
        newStreak: 2,
      );
      const ScoreBreakdown c = ScoreBreakdown(
        basePoints: 100,
        timeBonus: 30,
        streakBonus: 20,
        newStreak: 2,
      );

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(c)));
      expect(a.totalPoints, 160);
      expect(a.toString(), contains('total: 160'));
    });
  });

  group('StreakCalculator - daily play streaks', () {
    test('counts consecutive days ending today and deduplicates same-day matches', () {
      final DateTime today = DateTime(2026, 12, 15, 14, 30);
      final List<DateTime> played = <DateTime>[
        DateTime(2026, 12, 15, 9, 0),
        DateTime(2026, 12, 15, 13, 15),
        DateTime(2026, 12, 14, 22, 0),
        DateTime(2026, 12, 13, 8, 45),
        // Gap on Dec 12 breaks the streak before Dec 11
        DateTime(2026, 12, 11, 18, 0),
      ];

      expect(StreakCalculator.calculate(played, today), 3);
    });

    test('keeps streak alive when played yesterday but not yet today', () {
      final DateTime today = DateTime(2026, 12, 15, 10, 0);
      final List<DateTime> played = <DateTime>[
        DateTime(2026, 12, 14, 19, 0),
        DateTime(2026, 12, 13, 12, 0),
      ];

      expect(StreakCalculator.calculate(played, today), 2);
    });

    test('returns 0 when history is empty or last play was two days ago', () {
      final DateTime today = DateTime(2026, 12, 15, 10, 0);
      expect(StreakCalculator.calculate(const <DateTime>[], today), 0);
      expect(
        StreakCalculator.calculate(<DateTime>[DateTime(2026, 12, 13, 20)], today),
        0,
      );
    });
  });
}
