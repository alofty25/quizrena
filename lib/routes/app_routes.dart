import 'package:flutter/foundation.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';

/// Central named route constants for Quizrena, including deep-link targets
/// that notifications can open directly.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';
  static const String gameSetup = '/game-setup';
  static const String question = '/question';
  static const String results = '/results';
  static const String leaderboardProfile = '/leaderboard-profile';
  static const String questionPacks = '/question-packs';

  /// Notification & Results deep-link target: opens the Challenges tab.
  static const String challenge = '/challenge';

  /// Notification & Home deep-link target: starts today's Daily Challenge.
  static const String dailyChallenge = '/daily-challenge';
}

/// Optional arguments for [AppRoutes.login] when redirected by a route guard.
@immutable
class LoginRouteArgs {
  const LoginRouteArgs({
    this.redirectRoute,
    this.redirectArguments,
    this.showBack = false,
  });

  final String? redirectRoute;
  final Object? redirectArguments;
  final bool showBack;
}

/// Arguments for [AppRoutes.gameSetup].
@immutable
class GameSetupRouteArgs {
  const GameSetupRouteArgs({this.mode = GameMode.solo});

  final GameMode mode;
}

/// Arguments for [AppRoutes.question].
@immutable
class QuestionRouteArgs {
  const QuestionRouteArgs({
    this.playerName = 'Player 1',
    this.initialQuestions,
  });

  final String playerName;
  final List<Question>? initialQuestions;
}

/// Arguments for [AppRoutes.results].
@immutable
class ResultsRouteArgs {
  const ResultsRouteArgs({
    required this.records,
    required this.score,
    required this.totalTimeSeconds,
    this.players,
    this.playerName = 'Player 1',
    this.usedFiftyFifty = false,
    this.usedSkip = false,
    this.difficulty,
  });

  final List<MatchAnswerRecord> records;
  final int score;
  final int totalTimeSeconds;
  final List<PlayerScore>? players;
  final String playerName;
  final bool usedFiftyFifty;
  final bool usedSkip;
  final String? difficulty;
}

/// Arguments for [AppRoutes.leaderboardProfile].
@immutable
class LeaderboardProfileRouteArgs {
  const LeaderboardProfileRouteArgs({
    this.initialTab = 0,
    this.challengeBanner,
  });

  final int initialTab;
  final String? challengeBanner;
}

/// Arguments for [AppRoutes.challenge] (from Results or a notification).
@immutable
class ChallengeRouteArgs {
  const ChallengeRouteArgs({this.score, this.questionCount, this.challengeId});

  final int? score;
  final int? questionCount;
  final String? challengeId;
}
