import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/game/adaptive_difficulty.dart';
import 'core/game/difficulty_model.dart';
import 'core/services/flutter_tts_service.dart';
import 'core/services/microphone_permission_service.dart';
import 'core/services/speech_recognition_service.dart';
import 'core/services/speech_to_text_service.dart';
import 'core/services/tts_service.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/local/app_database.dart';
import 'data/datasources/local/database_key.dart';
import 'data/datasources/local/database_lifecycle.dart';
import 'core/config/chatbot_config.dart';
import 'core/services/auth_session.dart';
import 'data/datasources/remote/chatbot_service.dart';
import 'data/datasources/remote/trivia_api.dart';
import 'data/repositories/chat_repository.dart';
import 'data/repositories/difficulty_repository.dart';
import 'data/repositories/trivia_repository.dart';
import 'viewmodels/settings_viewmodel.dart';
import 'viewmodels/theme_viewmodel.dart';
import 'views/screens/splash_auth/splash_screen.dart';

import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'data/repositories/home_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Load the persisted theme before the first frame so the app starts in
  // the saved mode — avoids a light/dark flash on startup.
  final ThemeViewModel themeViewModel = ThemeViewModel();
  await themeViewModel.loadTheme();

  final SettingsViewModel settingsViewModel = SettingsViewModel();
  await settingsViewModel.loadSettings();

  // Created on first launch, upgraded when the schema version goes up,
  // encrypted with a key kept in the Android Keystore
  final AppDatabase database = await AppDatabase.open(
    password: await DatabaseKey().read(),
  );
  // Closed in the background, reopened on resume
  DatabaseLifecycle(database).start();

  // XGBoost trees for the adaptive difficulty, run on the device
  final DifficultyModel difficultyModel = await DifficultyModel.load();

  runApp(
    QuizrenaApp(
      themeViewModel: themeViewModel,
      settingsViewModel: settingsViewModel,
      database: database,
      difficultyModel: difficultyModel,
    ),
  );
}

/// Root widget: exposes [ThemeViewModel], [SettingsViewModel], [TtsService],
/// [SpeechRecognitionService], and [MicrophonePermissionService] to the tree
/// and applies the selected [ThemeMode] to the [MaterialApp].
class QuizrenaApp extends StatelessWidget {
  const QuizrenaApp({
    super.key,
    required this.themeViewModel,
    required this.settingsViewModel,
    required this.database,
    required this.difficultyModel,
    this.ttsService,
    this.speechService,
    this.permissionService,
  });

  final ThemeViewModel themeViewModel;
  final SettingsViewModel settingsViewModel;
  final AppDatabase database;
  final DifficultyModel difficultyModel;
  final TtsService? ttsService;
  final SpeechRecognitionService? speechService;
  final MicrophonePermissionService? permissionService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: database),
        Provider<TriviaRepository?>(
          create: (_) => TriviaRepository(database: database, api: TriviaApi()),
        ),
        Provider<DifficultyRepository?>(
          create: (_) => DifficultyRepository(
            database: database,
            rule: AdaptiveDifficulty(difficultyModel),
          ),
        ),
        Provider<HomeRepository?>(
          create: (_) => HomeRepository(database: database),
        ),
        // Qiri's chat is for logged-in players only
        Provider<AuthSession?>(create: (_) => const FirebaseAuthSession()),
        // Qiri support chat, talks to llama-server on the dev laptop
        Provider<ChatRepository?>(
          create: (_) => ChatRepository(
            service: ChatbotService(config: ChatbotConfig.fromEnvironment()),
          ),
          dispose: (_, ChatRepository? repository) => repository?.close(),
        ),
        Provider<TtsService>(
          create: (_) => ttsService ?? FlutterTtsService(),
          dispose: (_, TtsService service) {
            if (ttsService == null) {
              service.dispose();
            }
          },
        ),
        Provider<SpeechRecognitionService>(
          create: (_) => speechService ?? SpeechToTextService(),
          dispose: (_, SpeechRecognitionService service) {
            if (speechService == null) {
              service.dispose();
            }
          },
        ),
        Provider<MicrophonePermissionService>(
          create: (_) =>
              permissionService ?? const PermissionHandlerMicrophoneService(),
        ),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeViewModel),
        ChangeNotifierProvider<SettingsViewModel>.value(
          value: settingsViewModel,
        ),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (BuildContext context, ThemeViewModel viewModel, _) {
          return MaterialApp(
            title: 'Quizrena',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: viewModel.themeMode,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
