import 'package:flutter/foundation.dart';

@immutable
class PackQuestion {
  const PackQuestion({
    required this.text,
    required this.options,
    required this.correctIndex,
  });

  final String text;

  // Always four options
  final List<String> options;
  final int correctIndex;

  String get correctAnswer => options[correctIndex];
}

@immutable
class QuestionPack {
  const QuestionPack({
    required this.id,
    required this.name,
    required this.questions,
    this.author,
  });

  final String id;
  final String name;
  final List<PackQuestion> questions;

  // Null for the player's own packs
  final String? author;

  bool get isShared => author != null;

  // A copy always belongs to the player, so the author is dropped
  QuestionPack copyWith({
    String? id,
    String? name,
    List<PackQuestion>? questions,
  }) {
    return QuestionPack(
      id: id ?? this.id,
      name: name ?? this.name,
      questions: questions ?? this.questions,
    );
  }
}
