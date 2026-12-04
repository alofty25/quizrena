import 'package:quizrena/features/game_setup/models/difficulty.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/models/trivia_category.dart';

class GameSetupConfig {
  const GameSetupConfig({
    required this.mode,
    required this.category,
    required this.difficulty,
    required this.questionCount,
    required this.playerNames,
  });

  final GameMode mode;
  final TriviaCategory category;
  final Difficulty difficulty;
  final int questionCount;
  final List<String> playerNames;
}
