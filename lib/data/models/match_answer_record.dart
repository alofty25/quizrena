import 'package:flutter/foundation.dart';

import 'question_model.dart';

/// Immutable record of a player's outcome on a single question in a match.
///
/// Designed to power the Results & Review screen and map directly onto the
/// SQLite `match_answers` table defined in `docs/schema.sql`.
@immutable
class MatchAnswerRecord {
  const MatchAnswerRecord({
    required this.questionId,
    required this.question,
    required this.questionNumber,
    required this.chosenAnswer,
    required this.isCorrect,
    required this.timeTakenSeconds,
    required this.pointsEarned,
    required this.wasSkipped,
    this.usedFiftyFifty = false,
  });

  /// Identifier of the answered question (matches `Question.id`).
  final String questionId;

  /// Full question snapshot for Results & Review rendering.
  final Question question;

  /// 1-based position of this question within the match
  /// (matches `match_answers.question_number >= 1`).
  final int questionNumber;

  /// Option selected by the player, or `null` if skipped or timed out.
  final String? chosenAnswer;

  /// Whether [chosenAnswer] matched [Question.correctAnswer].
  final bool isCorrect;

  /// Elapsed seconds on this question, clamped to `[0, totalQuestionSeconds]`.
  final int timeTakenSeconds;

  /// Total points earned on this question (base + time bonus + streak bonus).
  final int pointsEarned;

  /// Whether the player consumed the Skip lifeline on this question.
  final bool wasSkipped;

  /// Whether the player activated the 50/50 lifeline on this question.
  final bool usedFiftyFifty;

  /// Whether any lifeline (50/50 or Skip) was used on this question.
  bool get usedAnyLifeline => usedFiftyFifty || wasSkipped;

  /// Whether the question ended because the countdown reached `0`.
  bool get wasTimedOut => !wasSkipped && chosenAnswer == null;

  /// Elapsed time in milliseconds for the SQLite `time_taken_ms` column.
  int get timeTakenMs => timeTakenSeconds * 1000;

  /// Serializes this record into a row matching the SQLite `match_answers`
  /// schema (`docs/schema.sql`).
  Map<String, dynamic> toDbMap({
    required String id,
    required String participantId,
    bool isPackQuestion = false,
  }) {
    return <String, dynamic>{
      'id': id,
      'participant_id': participantId,
      'question_number': questionNumber,
      'cached_question_id': isPackQuestion ? null : questionId,
      'pack_question_id': isPackQuestion ? questionId : null,
      'chosen_answer': chosenAnswer,
      'is_correct': isCorrect ? 1 : 0,
      'time_taken_ms': timeTakenMs,
    };
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is MatchAnswerRecord &&
        other.questionId == questionId &&
        other.questionNumber == questionNumber &&
        other.chosenAnswer == chosenAnswer &&
        other.isCorrect == isCorrect &&
        other.timeTakenSeconds == timeTakenSeconds &&
        other.pointsEarned == pointsEarned &&
        other.wasSkipped == wasSkipped &&
        other.usedFiftyFifty == usedFiftyFifty;
  }

  @override
  int get hashCode => Object.hash(
    questionId,
    questionNumber,
    chosenAnswer,
    isCorrect,
    timeTakenSeconds,
    pointsEarned,
    wasSkipped,
    usedFiftyFifty,
  );

  @override
  String toString() {
    return 'MatchAnswerRecord(q#$questionNumber, id: $questionId, '
        'chosen: $chosenAnswer, correct: $isCorrect, '
        'time: ${timeTakenSeconds}s, points: $pointsEarned, '
        'skipped: $wasSkipped, fiftyFifty: $usedFiftyFifty)';
  }
}
