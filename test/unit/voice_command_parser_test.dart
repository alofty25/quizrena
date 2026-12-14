import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';

void main() {
  group('VoiceCommandParser on Home', () {
    test('parses agreed home navigation commands', () {
      expect(
        VoiceCommandParser.parse('play solo', screen: VoiceScreenContext.home),
        VoiceCommandAction.playSolo,
      );
      expect(
        VoiceCommandParser.parse(
          'Daily Challenge!',
          screen: VoiceScreenContext.home,
        ),
        VoiceCommandAction.dailyChallenge,
      );
      expect(
        VoiceCommandParser.parse(
          'open leaderboard',
          screen: VoiceScreenContext.home,
        ),
        VoiceCommandAction.leaderboard,
      );
      expect(
        VoiceCommandParser.parse('my packs', screen: VoiceScreenContext.home),
        VoiceCommandAction.myPacks,
      );
      expect(
        VoiceCommandParser.parse('settings', screen: VoiceScreenContext.home),
        VoiceCommandAction.settings,
      );
    });

    test('ignores commands belonging to other screens on Home', () {
      expect(
        VoiceCommandParser.parse(
          'fifty fifty',
          screen: VoiceScreenContext.home,
        ),
        isNull,
      );
      expect(
        VoiceCommandParser.parse('play again', screen: VoiceScreenContext.home),
        isNull,
      );
    });
  });

  group('VoiceCommandParser on Question', () {
    test('parses question screen commands', () {
      expect(
        VoiceCommandParser.parse(
          'repeat question',
          screen: VoiceScreenContext.question,
        ),
        VoiceCommandAction.repeatQuestion,
      );
      expect(
        VoiceCommandParser.parse(
          'fifty fifty',
          screen: VoiceScreenContext.question,
        ),
        VoiceCommandAction.fiftyFifty,
      );
      expect(
        VoiceCommandParser.parse('50/50', screen: VoiceScreenContext.question),
        VoiceCommandAction.fiftyFifty,
      );
      expect(
        VoiceCommandParser.parse('skip', screen: VoiceScreenContext.question),
        VoiceCommandAction.skip,
      );
    });

    test(
      'returns null for spoken quiz answers so answer parser handles them',
      () {
        expect(
          VoiceCommandParser.parse(
            'option B',
            screen: VoiceScreenContext.question,
          ),
          isNull,
        );
        expect(
          VoiceCommandParser.parse(
            'Saturn',
            screen: VoiceScreenContext.question,
          ),
          isNull,
        );
      },
    );
  });

  group('VoiceCommandParser on Results and Game Setup', () {
    test('parses results screen commands', () {
      expect(
        VoiceCommandParser.parse(
          'play again',
          screen: VoiceScreenContext.results,
        ),
        VoiceCommandAction.playAgain,
      );
      expect(
        VoiceCommandParser.parse('home', screen: VoiceScreenContext.results),
        VoiceCommandAction.home,
      );
    });

    test('parses game setup and secondary screen commands', () {
      expect(
        VoiceCommandParser.parse(
          'start game',
          screen: VoiceScreenContext.gameSetup,
        ),
        VoiceCommandAction.startGame,
      );
      expect(
        VoiceCommandParser.parse(
          'go home',
          screen: VoiceScreenContext.settings,
        ),
        VoiceCommandAction.home,
      );
    });
  });

  group('Help command and alternates', () {
    test('parses help on every screen', () {
      for (final VoiceScreenContext screen in VoiceScreenContext.values) {
        expect(
          VoiceCommandParser.parse('help', screen: screen),
          VoiceCommandAction.help,
        );
        expect(VoiceCommandParser.commandsFor(screen), isNotEmpty);
      }
    });

    test('matches first valid alternate transcript', () {
      expect(
        VoiceCommandParser.parseWithAlternates(const <String>[
          'banana',
          'fifty fifty',
        ], screen: VoiceScreenContext.question),
        VoiceCommandAction.fiftyFifty,
      );
    });
  });
}
