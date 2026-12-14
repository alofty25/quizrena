import 'package:flutter/foundation.dart';

enum VoiceScreenContext {
  home,
  gameSetup,
  question,
  results,
  leaderboardProfile,
  questionPacks,
  settings,
}

enum VoiceCommandAction {
  playSolo,
  dailyChallenge,
  leaderboard,
  myPacks,
  settings,
  startGame,
  repeatQuestion,
  fiftyFifty,
  skip,
  playAgain,
  home,
  help,
}

@immutable
class VoiceCommandSpec {
  const VoiceCommandSpec({
    required this.action,
    required this.phrase,
    required this.description,
  });

  final VoiceCommandAction action;
  final String phrase;
  final String description;
}

abstract final class VoiceCommandParser {
  static const VoiceCommandSpec _helpSpec = VoiceCommandSpec(
    action: VoiceCommandAction.help,
    phrase: 'Help',
    description: 'Show available voice commands for this screen',
  );

  static const List<VoiceCommandSpec> _homeCommands = <VoiceCommandSpec>[
    VoiceCommandSpec(
      action: VoiceCommandAction.playSolo,
      phrase: 'Play solo',
      description: 'Open solo game setup',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.dailyChallenge,
      phrase: 'Daily challenge',
      description: 'Start today\'s daily challenge',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.leaderboard,
      phrase: 'Leaderboard',
      description: 'Open leaderboards and profile',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.myPacks,
      phrase: 'My packs',
      description: 'Open question packs',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.settings,
      phrase: 'Settings',
      description: 'Open app settings',
    ),
    _helpSpec,
  ];

  static const List<VoiceCommandSpec> _gameSetupCommands = <VoiceCommandSpec>[
    VoiceCommandSpec(
      action: VoiceCommandAction.startGame,
      phrase: 'Start game',
      description: 'Begin the match with the selected options',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.home,
      phrase: 'Home',
      description: 'Return to the home screen',
    ),
    _helpSpec,
  ];

  static const List<VoiceCommandSpec> _questionCommands = <VoiceCommandSpec>[
    VoiceCommandSpec(
      action: VoiceCommandAction.repeatQuestion,
      phrase: 'Repeat question',
      description: 'Read the current question and options aloud',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.fiftyFifty,
      phrase: 'Fifty fifty',
      description: 'Use the 50/50 lifeline',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.skip,
      phrase: 'Skip',
      description: 'Skip the current question',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.home,
      phrase: 'Home',
      description: 'Leave the match and return home',
    ),
    _helpSpec,
  ];

  static const List<VoiceCommandSpec> _resultsCommands = <VoiceCommandSpec>[
    VoiceCommandSpec(
      action: VoiceCommandAction.playAgain,
      phrase: 'Play again',
      description: 'Start a new round with the same questions',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.home,
      phrase: 'Home',
      description: 'Return to the home screen',
    ),
    VoiceCommandSpec(
      action: VoiceCommandAction.leaderboard,
      phrase: 'Leaderboard',
      description: 'Open leaderboards and profile',
    ),
    _helpSpec,
  ];

  static const List<VoiceCommandSpec> _secondaryCommands = <VoiceCommandSpec>[
    VoiceCommandSpec(
      action: VoiceCommandAction.home,
      phrase: 'Home',
      description: 'Return to the home screen',
    ),
    _helpSpec,
  ];

  static List<VoiceCommandSpec> commandsFor(VoiceScreenContext screen) {
    return switch (screen) {
      VoiceScreenContext.home => _homeCommands,
      VoiceScreenContext.gameSetup => _gameSetupCommands,
      VoiceScreenContext.question => _questionCommands,
      VoiceScreenContext.results => _resultsCommands,
      VoiceScreenContext.leaderboardProfile ||
      VoiceScreenContext.questionPacks ||
      VoiceScreenContext.settings => _secondaryCommands,
    };
  }

  static VoiceCommandAction? parse(
      String transcript, {
        required VoiceScreenContext screen,
      }) {
    final String normalized = _normalize(transcript);
    if (normalized.isEmpty) {
      return null;
    }

    if (_matchesAny(normalized, const <String>[
      'help',
      'voice help',
      'commands',
      'voice commands',
      'what can i say',
      'show commands',
    ])) {
      return VoiceCommandAction.help;
    }

    switch (screen) {
      case VoiceScreenContext.home:
        if (_matchesAny(normalized, const <String>[
          'play solo',
          'solo',
          'start solo',
          'solo mode',
        ])) {
          return VoiceCommandAction.playSolo;
        }
        if (_matchesAny(normalized, const <String>[
          'daily challenge',
          'daily',
          'play daily',
          'start daily challenge',
        ])) {
          return VoiceCommandAction.dailyChallenge;
        }
        if (_matchesAny(normalized, const <String>[
          'leaderboard',
          'leaderboards',
          'open leaderboard',
          'profile',
          'rankings',
        ])) {
          return VoiceCommandAction.leaderboard;
        }
        if (_matchesAny(normalized, const <String>[
          'my packs',
          'question packs',
          'packs',
          'open packs',
        ])) {
          return VoiceCommandAction.myPacks;
        }
        if (_matchesAny(normalized, const <String>[
          'settings',
          'open settings',
          'preferences',
        ])) {
          return VoiceCommandAction.settings;
        }
        return null;

      case VoiceScreenContext.gameSetup:
        if (_matchesAny(normalized, const <String>[
          'start game',
          'start',
          'begin',
          'play',
          'start match',
        ])) {
          return VoiceCommandAction.startGame;
        }
        if (_matchesHome(normalized)) {
          return VoiceCommandAction.home;
        }
        return null;

      case VoiceScreenContext.question:
        if (_matchesAny(normalized, const <String>[
          'repeat question',
          'repeat',
          'read again',
          'read question',
          'say again',
        ])) {
          return VoiceCommandAction.repeatQuestion;
        }
        if (_matchesAny(normalized, const <String>[
          'fifty fifty',
          '50 50',
          '5050',
          'use fifty fifty',
          'use 50 50',
        ])) {
          return VoiceCommandAction.fiftyFifty;
        }
        if (_matchesAny(normalized, const <String>[
          'skip',
          'skip question',
          'pass',
          'next question',
        ])) {
          return VoiceCommandAction.skip;
        }
        if (_matchesHome(normalized)) {
          return VoiceCommandAction.home;
        }
        return null;

      case VoiceScreenContext.results:
        if (_matchesAny(normalized, const <String>[
          'play again',
          'again',
          'rematch',
          'retry',
        ])) {
          return VoiceCommandAction.playAgain;
        }
        if (_matchesAny(normalized, const <String>[
          'leaderboard',
          'leaderboards',
          'rankings',
        ])) {
          return VoiceCommandAction.leaderboard;
        }
        if (_matchesHome(normalized)) {
          return VoiceCommandAction.home;
        }
        return null;

      case VoiceScreenContext.leaderboardProfile:
      case VoiceScreenContext.questionPacks:
      case VoiceScreenContext.settings:
        if (_matchesHome(normalized)) {
          return VoiceCommandAction.home;
        }
        return null;
    }
  }

  static VoiceCommandAction? parseWithAlternates(
      Iterable<String> candidates, {
        required VoiceScreenContext screen,
      }) {
    for (final String candidate in candidates) {
      final VoiceCommandAction? match = parse(candidate, screen: screen);
      if (match != null) {
        return match;
      }
    }
    return null;
  }

  static bool _matchesHome(String normalized) {
    return _matchesAny(normalized, const <String>[
      'home',
      'go home',
      'back home',
      'back to home',
      'main menu',
    ]);
  }

  static bool _matchesAny(String normalized, List<String> aliases) {
    for (final String alias in aliases) {
      if (normalized == alias ||
          normalized.startsWith('$alias ') ||
          normalized.endsWith(' $alias')) {
        return true;
      }
    }
    return false;
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}