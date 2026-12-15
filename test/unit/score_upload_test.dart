import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/data/models/score_upload.dart';

void main() {
  final ScoreUpload score = ScoreUpload(
    participantId: 'p1',
    uid: 'uid-1',
    nickname: 'Mona',
    score: 500,
    correctCount: 4,
    questionCount: 5,
    weekKey: '2026-W51',
    finishedAt: DateTime.utc(2026, 12, 15),
  );

  test('the first score of a week is the best one', () {
    expect(score.beats(null), isTrue);
  });

  test('only a higher score replaces the weekly best', () {
    expect(score.beats(499), isTrue);
    expect(score.beats(500), isFalse);
    expect(score.beats(501), isFalse);
  });

  test('there is one weekly document per player and week', () {
    expect(score.weeklyId, '2026-W51_uid-1');
  });
}
