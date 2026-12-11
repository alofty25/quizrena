import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/viewmodels/theme_viewmodel.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';
import 'package:quizrena/views/screens/leaderboard_profile/leaderboard_profile_screen.dart';
import 'package:quizrena/views/screens/question/question_screen.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/question_packs/question_packs_screen.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';
import 'package:quizrena/views/screens/settings/settings_screen.dart';
import 'package:quizrena/views/screens/splash_auth/forgot_password_screen.dart';
import 'package:quizrena/views/screens/splash_auth/login_screen.dart';
import 'package:quizrena/views/screens/splash_auth/register_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockTtsService implements TtsService {
  int speakCalls = 0;
  int stopCalls = 0;

  @override
  Future<void> speak(String text) async => speakCalls++;

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> dispose() async {}
}

class _MockPermissionService implements MicrophonePermissionService {
  @override
  Future<MicrophonePermissionState> checkStatus() async =>
      MicrophonePermissionState.granted;

  @override
  Future<MicrophonePermissionState> requestPermission() async =>
      MicrophonePermissionState.granted;

  @override
  Future<bool> openSettings() async => true;
}

class _MockSpeechService implements SpeechRecognitionService {
  bool _listening = false;
  void Function(SpeechTranscript transcript)? _onResult;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool> startListening({
    required void Function(SpeechTranscript transcript) onResult,
    void Function(bool isListening)? onListeningChanged,
    void Function(SpeechFailureReason reason, String message)? onError,
    Duration listenFor = const Duration(seconds: 8),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    _listening = true;
    _onResult = onResult;
    return true;
  }

  @override
  Future<void> stopListening() async => _listening = false;

  @override
  Future<void> cancelListening() async => _listening = false;

  @override
  Future<void> dispose() async {}

  void emitFinal(String words) {
    _listening = false;
    _onResult?.call(SpeechTranscript(words: words, isFinal: true));
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required Widget home,
  Size size = const Size(420, 860),
  ThemeViewModel? themeViewModel,
  SettingsViewModel? settingsViewModel,
  _MockTtsService? ttsService,
  _MockSpeechService? speechService,
  _MockPermissionService? permissionService,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  final ThemeViewModel themeVm = themeViewModel ?? ThemeViewModel();
  final SettingsViewModel settingsVm =
      settingsViewModel ?? SettingsViewModel(initialAutoReadQuestions: true);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<TtsService>.value(value: ttsService ?? _MockTtsService()),
        Provider<SpeechRecognitionService>.value(
          value: speechService ?? _MockSpeechService(),
        ),
        Provider<MicrophonePermissionService>.value(
          value: permissionService ?? _MockPermissionService(),
        ),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeVm),
        ChangeNotifierProvider<SettingsViewModel>.value(value: settingsVm),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (BuildContext context, ThemeViewModel vm, _) {
          return MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: vm.themeMode,
            home: home,
          );
        },
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Home workflow', () {
    testWidgets(
      'home switches between phone list and tablet grid at breakpoint',
      (WidgetTester tester) async {
        await _pumpApp(
          tester,
          home: const HomeScreen(),
          size: Size(Breakpoints.tablet - 1, 900),
        );
        expect(find.byType(GridView), findsNothing);
        expect(find.text('Daily Challenge'), findsOneWidget);
        expect(find.text('Solo'), findsOneWidget);

        await _pumpApp(
          tester,
          home: const HomeScreen(),
          size: const Size(1000, 800),
        );
        expect(find.byType(GridView), findsOneWidget);
        expect(find.text('Pass & Play'), findsOneWidget);
      },
    );

    testWidgets('home navigates to leaderboard, packs, settings, and setup', (
      WidgetTester tester,
    ) async {
      await _pumpApp(
        tester,
        home: const HomeScreen(),
        size: const Size(1000, 900),
      );

      await tester.tap(find.text('Leaderboards & Profile'));
      await tester.pumpAndSettle();
      expect(find.byType(LeaderboardProfileScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Question Packs'));
      await tester.pumpAndSettle();
      expect(find.byType(QuestionPacksScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Solo'));
      await tester.pumpAndSettle();
      expect(find.byType(GameSetupScreen), findsOneWidget);
    });
  });

  group('Game Setup workflow & validation', () {
    testWidgets(
      'game setup shows empty and duplicate player validation errors',
      (WidgetTester tester) async {
        await _pumpApp(
          tester,
          home: const GameSetupScreen(mode: GameMode.passAndPlay),
        );

        await tester.tap(find.text('Start'));
        await tester.pump();
        expect(find.text('Enter a name'), findsNWidgets(2));
        expect(find.byType(QuestionScreen), findsNothing);

        final Finder fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Alice');
        await tester.enterText(fields.at(1), 'alice');
        await tester.pump();
        expect(find.text('Names must be unique'), findsNWidgets(2));

        await tester.tap(find.text('Start'));
        await tester.pump();
        expect(find.byType(QuestionScreen), findsNothing);

        await tester.enterText(fields.at(1), 'Bob');
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(find.byType(QuestionScreen), findsOneWidget);
      },
    );

    testWidgets('game setup switches to two-pane layout at tablet breakpoint', (
      WidgetTester tester,
    ) async {
      await _pumpApp(
        tester,
        home: const GameSetupScreen(),
        size: Size(Breakpoints.tablet - 1, 900),
      );
      expect(find.byType(VerticalDivider), findsNothing);

      await _pumpApp(
        tester,
        home: const GameSetupScreen(),
        size: const Size(Breakpoints.tablet, 900),
      );
      expect(find.byType(VerticalDivider), findsOneWidget);
    });
  });

  group('Question workflow (breakpoint & lifelines)', () {
    testWidgets('question switches 1-column to 2x2 grid at tablet breakpoint', (
      WidgetTester tester,
    ) async {
      await _pumpApp(
        tester,
        home: const QuestionScreen(),
        size: Size(Breakpoints.tablet - 1, 900),
      );
      final Offset p0Phone = tester.getTopLeft(find.byType(AnswerOption).at(0));
      final Offset p1Phone = tester.getTopLeft(find.byType(AnswerOption).at(1));
      expect(p1Phone.dx, p0Phone.dx);
      expect(p1Phone.dy, greaterThan(p0Phone.dy));

      await _pumpApp(
        tester,
        home: const QuestionScreen(),
        size: const Size(Breakpoints.tablet, 900),
      );
      final Offset p0Tab = tester.getTopLeft(find.byType(AnswerOption).at(0));
      final Offset p1Tab = tester.getTopLeft(find.byType(AnswerOption).at(1));
      final Offset p2Tab = tester.getTopLeft(find.byType(AnswerOption).at(2));
      expect(p1Tab.dy, p0Tab.dy);
      expect(p1Tab.dx, greaterThan(p0Tab.dx));
      expect(p2Tab.dx, p0Tab.dx);
      expect(p2Tab.dy, greaterThan(p0Tab.dy));
    });

    testWidgets('question lifelines 50/50, Skip, and mocked Mic work', (
      WidgetTester tester,
    ) async {
      final _MockTtsService tts = _MockTtsService();
      final _MockSpeechService speech = _MockSpeechService();

      await _pumpApp(
        tester,
        home: const QuestionScreen(),
        ttsService: tts,
        speechService: speech,
      );
      expect(tts.speakCalls, 1);

      // 50/50 removes two wrong options and disables itself.
      await tester.tap(find.text('50/50'));
      await tester.pump();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, '50/50'),
            )
            .onPressed,
        isNull,
      );

      // Mic selects an option via mocked speech service and stops TTS.
      await tester.tap(find.byTooltip('Answer by voice'));
      await tester.pump();
      speech.emitFinal('option B');
      await tester.pump();
      expect(
        tester.widget<AnswerOption>(find.byType(AnswerOption).at(1)).state,
        AnswerState.selected,
      );
      expect(tts.stopCalls, greaterThan(0));

      // Skip clears selection and disables itself.
      await tester.tap(find.text('Skip'));
      await tester.pump();
      expect(
        tester.widget<AnswerOption>(find.byType(AnswerOption).at(1)).state,
        AnswerState.idle,
      );
      expect(
        tester
            .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Skip'))
            .onPressed,
        isNull,
      );
    });
  });

  group('Results workflow', () {
    testWidgets(
      'results switches layout at tablet breakpoint and shows actions',
      (WidgetTester tester) async {
        final records = buildSampleRecords(4);
        final Widget screen = ResultsScreen(
          records: records,
          score: sampleScore(records),
          totalTimeSeconds: sampleTotalTime(records),
        );

        await _pumpApp(
          tester,
          home: screen,
          size: Size(Breakpoints.tablet - 1, 900),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CustomScrollView), findsOneWidget);
        expect(find.text('Play again'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);

        await _pumpApp(
          tester,
          home: screen,
          size: const Size(Breakpoints.tablet, 900),
        );
        await tester.pumpAndSettle();
        expect(find.byType(CustomScrollView), findsNothing);
        expect(
          tester.getTopLeft(find.text('Review')).dx,
          greaterThan(tester.getTopRight(find.text('Final score')).dx),
        );
      },
    );
  });

  group('Auth forms workflow', () {
    testWidgets(
      'login validates email/password, toggles obscure text, navigates',
      (WidgetTester tester) async {
        await _pumpApp(tester, home: const LoginScreen());

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email'),
          'bad-email',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          '123',
        );
        await tester.tap(find.text('Log in'));
        await tester.pump();
        expect(find.text('Please enter a valid email'), findsOneWidget);
        expect(
          find.text('Password must at least be 6 characters'),
          findsOneWidget,
        );

        final EditableText pwdBefore = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Password'),
            matching: find.byType(EditableText),
          ),
        );
        expect(pwdBefore.obscureText, isTrue);

        await tester.tap(find.byTooltip('Show or hide password'));
        await tester.pump();
        final EditableText pwdAfter = tester.widget<EditableText>(
          find.descendant(
            of: find.widgetWithText(TextFormField, 'Password'),
            matching: find.byType(EditableText),
          ),
        );
        expect(pwdAfter.obscureText, isFalse);

        await tester.tap(find.text('Create an account'));
        await tester.pumpAndSettle();
        expect(find.byType(RegisterScreen), findsOneWidget);

        await tester.tap(find.text('Already have an account? Log in'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Forgot password?'));
        await tester.pumpAndSettle();
        expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      },
    );

    testWidgets('register and forgot password validate form inputs', (
      WidgetTester tester,
    ) async {
      await _pumpApp(tester, home: const RegisterScreen());
      await tester.tap(find.text('Register'));
      await tester.pump();
      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);

      await _pumpApp(tester, home: const ForgotPasswordScreen());
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email'),
        'invalid',
      );
      await tester.tap(find.text('Send reset link'));
      await tester.pump();
      expect(find.text('Please enter a valid email'), findsOneWidget);
    });
  });

  group('Theme workflow & persistence', () {
    testWidgets(
      'toggling light/dark changes active theme and restores saved choice',
      (WidgetTester tester) async {
        final ThemeViewModel vm = ThemeViewModel();
        await _pumpApp(tester, home: const HomeScreen(), themeViewModel: vm);

        expect(
          Theme.of(tester.element(find.byType(HomeScreen))).brightness,
          Brightness.light,
        );

        await tester.tap(find.byTooltip('Toggle theme'));
        await tester.pumpAndSettle();
        expect(vm.themeMode, ThemeMode.dark);
        expect(
          Theme.of(tester.element(find.byType(HomeScreen))).brightness,
          Brightness.dark,
        );

        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(StorageKeys.themeMode), ThemeMode.dark.name);

        // Simulate restart with a fresh ThemeViewModel restoring from storage.
        final ThemeViewModel restored = ThemeViewModel();
        await restored.loadTheme();
        expect(restored.themeMode, ThemeMode.dark);

        await _pumpApp(
          tester,
          home: const HomeScreen(),
          themeViewModel: restored,
        );
        expect(
          Theme.of(tester.element(find.byType(HomeScreen))).brightness,
          Brightness.dark,
        );
      },
    );
  });
}
