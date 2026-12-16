import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/data/datasources/firebase/profile_remote_data_source.dart';
import 'package:quizrena/data/repositories/profile_repository.dart';

import 'core/config/chatbot_config.dart';
import 'core/config/trivia_api_config.dart';
import 'core/game/adaptive_difficulty.dart';
import 'core/game/difficulty_model.dart';
import 'core/network/trivia_dio.dart';
import 'core/services/auth_session.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/flutter_tts_service.dart';
import 'core/services/microphone_permission_service.dart';
import 'core/services/ml_kit_translator_service.dart';
import 'core/services/speech_recognition_service.dart';
import 'core/services/speech_to_text_service.dart';
import 'core/services/tts_service.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/firebase/score_remote_data_source.dart';
import 'data/datasources/local/app_database.dart';
import 'data/datasources/local/database_key.dart';
import 'data/datasources/local/database_lifecycle.dart';
import 'data/datasources/local/trivia_session_token_store.dart';
import 'data/datasources/remote/chatbot_service.dart';
import 'data/datasources/remote/trivia_api.dart';
import 'data/repositories/chat_repository.dart';
import 'data/repositories/difficulty_repository.dart';
import 'data/repositories/home_repository.dart';
import 'data/repositories/leaderboard_repository.dart';
import 'data/repositories/match_repository.dart';
import 'data/repositories/score_sync_repository.dart';
import 'data/repositories/translation_repository.dart';
import 'data/repositories/trivia_repository.dart';
import 'firebase_options.dart';
import 'routes/app_router.dart';
import 'routes/app_routes.dart';
import 'viewmodels/auth_session_viewmodel.dart';
import 'viewmodels/game_viewmodel.dart';
import 'viewmodels/question_language_viewmodel.dart';
import 'viewmodels/settings_viewmodel.dart';
import 'viewmodels/sync_view_model.dart';
import 'viewmodels/theme_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Load the persisted theme before the first frame so the app starts in
  // the saved mode — avoids a light/dark flash on startup.
  final ThemeViewModel themeViewModel = ThemeViewModel();
  await themeViewModel.loadTheme();

  final SettingsViewModel settingsViewModel = SettingsViewModel();
  await settingsViewModel.loadSettings();

  final QuestionLanguageViewModel questionLanguageViewModel =
      QuestionLanguageViewModel(
        repository: TranslationRepository(translator: MlKitTranslatorService()),
      );
  await questionLanguageViewModel.loadLanguage();

  // Created on first launch, upgraded when the schema version goes up,
  // encrypted with a key kept in the Android Keystore
  final AppDatabase database = await AppDatabase.open(
    password: await DatabaseKey().read(),
  );
  // Closed in the background, reopened on resume
  DatabaseLifecycle(database).start();

  // XGBoost trees for the adaptive difficulty, run on the device
  final DifficultyModel difficultyModel = await DifficultyModel.load();

  final AuthSessionViewModel authSession = AuthSessionViewModel(
    listenToFirebase: true,
  );

  // Uploads queued scores. Started after DatabaseLifecycle, so on resume the
  // database is reopened first.
  final SyncViewModel syncViewModel = SyncViewModel(
    repository: ScoreSyncRepository(
      database: database,
      remote: FirestoreScoreDataSource(FirebaseFirestore.instance),
    ),
    connectivity: ConnectivityPlusService(),
    session: authSession,
  );
  unawaited(syncViewModel.start());

  runApp(
    QuizrenaApp(
      themeViewModel: themeViewModel,
      settingsViewModel: settingsViewModel,
      questionLanguageViewModel: questionLanguageViewModel,
      database: database,
      difficultyModel: difficultyModel,
      authSession: authSession,
      syncViewModel: syncViewModel,
    ),
  );
}

/// Root widget: exposes app-wide ViewModels and services to the tree, applies
/// the selected [ThemeMode], and wires all screens through [AppRouter].
class QuizrenaApp extends StatefulWidget {
  const QuizrenaApp({
    super.key,
    required this.themeViewModel,
    this.settingsViewModel,
    this.questionLanguageViewModel,
    this.database,
    this.difficultyModel,
    this.triviaRepository,
    this.matchRepository,
    this.authSession,
    this.syncViewModel,
    this.gameViewModel,
    this.ttsService,
    this.speechService,
    this.permissionService,
    this.initialRoute = AppRoutes.splash,
  });

  final ThemeViewModel themeViewModel;
  final SettingsViewModel? settingsViewModel;
  final QuestionLanguageViewModel? questionLanguageViewModel;
  final AppDatabase? database;
  final DifficultyModel? difficultyModel;
  final TriviaRepository? triviaRepository;
  final MatchRepository? matchRepository;
  final AuthSessionViewModel? authSession;
  final SyncViewModel? syncViewModel;
  final GameViewModel? gameViewModel;
  final TtsService? ttsService;
  final SpeechRecognitionService? speechService;
  final MicrophonePermissionService? permissionService;
  final String initialRoute;

  @override
  State<QuizrenaApp> createState() => _QuizrenaAppState();
}

class _QuizrenaAppState extends State<QuizrenaApp> {
  AuthSessionViewModel? _ownedAuthSession;
  GameViewModel? _ownedGameViewModel;

  late final AuthSessionViewModel _authSession;
  late final GameViewModel _gameViewModel;
  late final AppRouter _appRouter;

  @override
  void initState() {
    super.initState();
    if (widget.authSession != null) {
      _authSession = widget.authSession!;
    } else {
      _ownedAuthSession = AuthSessionViewModel();
      _authSession = _ownedAuthSession!;
    }

    if (widget.gameViewModel != null) {
      _gameViewModel = widget.gameViewModel!;
    } else {
      _ownedGameViewModel = GameViewModel();
      _gameViewModel = _ownedGameViewModel!;
    }

    _appRouter = AppRouter(
      authSession: _authSession,
      gameViewModel: _gameViewModel,
    );
  }

  @override
  void dispose() {
    _ownedAuthSession?.dispose();
    _ownedGameViewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppDatabase? database = widget.database;
    final DifficultyModel? difficultyModel = widget.difficultyModel;
    final SettingsViewModel? settingsViewModel = widget.settingsViewModel;
    final QuestionLanguageViewModel? questionLanguageViewModel =
        widget.questionLanguageViewModel;
    final SyncViewModel? syncViewModel = widget.syncViewModel;

    return MultiProvider(
      providers: [
        Provider<Dio>(
          create: (_) => createTriviaDio(TriviaApiConfig.fromEnvironment()),
          dispose: (_, dio) => dio.close(force: true),
        ),
        if (database != null) ...[
          Provider<AppDatabase>.value(value: database),
          Provider<TriviaRepository?>(
            create: (_) =>
                widget.triviaRepository ??
                TriviaRepository(
                  database: database,
                  api: TriviaApi(tokenStore: TriviaSessionTokenStore()),
                ),
          ),
          Provider<MatchRepository?>(
            create: (_) =>
                widget.matchRepository ?? MatchRepository(database: database),
          ),
          Provider<HomeRepository?>(
            create: (_) => HomeRepository(database: database),
          ),
          if (difficultyModel != null)
            Provider<DifficultyRepository?>(
              create: (_) => DifficultyRepository(
                database: database,
                rule: AdaptiveDifficulty(difficultyModel),
              ),
            ),
          Provider<ProfileRepository>(
            create: (_) => ProfileRepository(
              database: database,
              remote: FirestoreDataSource(FirebaseFirestore.instance),
            ),
          ),
        ] else ...[
          if (widget.triviaRepository != null)
            Provider<TriviaRepository?>.value(value: widget.triviaRepository),
          if (widget.matchRepository != null)
            Provider<MatchRepository?>.value(value: widget.matchRepository),
        ],
        Provider<LeaderboardRepository>(
          create: (_) => LeaderboardRepository(FirebaseFirestore.instance),
        ),
        // Qiri's chat is for logged-in players only
        Provider<AuthSession?>(create: (_) => _SessionAuth(_authSession)),
        // Qiri support chat, talks to llama-server on the dev laptop
        Provider<ChatRepository?>(
          create: (_) => ChatRepository(
            service: ChatbotService(config: ChatbotConfig.fromEnvironment()),
          ),
          dispose: (_, ChatRepository? repository) => repository?.close(),
        ),
        Provider<TtsService>(
          create: (_) => widget.ttsService ?? FlutterTtsService(),
          dispose: (_, TtsService service) {
            if (widget.ttsService == null) {
              service.dispose();
            }
          },
        ),
        Provider<SpeechRecognitionService>(
          create: (_) => widget.speechService ?? SpeechToTextService(),
          dispose: (_, SpeechRecognitionService service) {
            if (widget.speechService == null) {
              service.dispose();
            }
          },
        ),
        Provider<MicrophonePermissionService>(
          create: (_) =>
              widget.permissionService ??
              const PermissionHandlerMicrophoneService(),
        ),
        ChangeNotifierProvider<ThemeViewModel>.value(
          value: widget.themeViewModel,
        ),
        if (settingsViewModel != null)
          ChangeNotifierProvider<SettingsViewModel>.value(
            value: settingsViewModel,
          ),
        if (questionLanguageViewModel != null)
          ChangeNotifierProvider<QuestionLanguageViewModel>.value(
            value: questionLanguageViewModel,
          ),
        ChangeNotifierProvider<AuthSessionViewModel>.value(value: _authSession),
        if (syncViewModel != null)
          ChangeNotifierProvider<SyncViewModel>.value(value: syncViewModel),
        ChangeNotifierProvider<GameViewModel>.value(value: _gameViewModel),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (BuildContext context, ThemeViewModel viewModel, _) {
          return MaterialApp(
            title: 'Quizrena',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: viewModel.themeMode,
            initialRoute: widget.initialRoute,
            onGenerateInitialRoutes: _appRouter.onGenerateInitialRoutes,
            onGenerateRoute: _appRouter.onGenerateRoute,
          );
        },
      ),
    );
  }
}

/// Lets Qiri's login check follow the app's session, so it agrees with the
/// route guards.
class _SessionAuth implements AuthSession {
  _SessionAuth(this.session);

  final AuthSessionViewModel session;

  @override
  bool get isLoggedIn => session.isAuthenticated;

  @override
  Future<void> signOut() => session.signOut();
}
