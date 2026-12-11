import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/datasources/local/app_database.dart';
import 'data/datasources/local/database_key.dart';
import 'data/datasources/local/database_lifecycle.dart';
import 'firebase_options.dart';
import 'routes/app_router.dart';
import 'routes/app_routes.dart';
import 'viewmodels/auth_session_viewmodel.dart';
import 'viewmodels/game_viewmodel.dart';
import 'viewmodels/theme_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Load the persisted theme before the first frame so the app starts in
  // the saved mode — avoids a light/dark flash on startup.
  final ThemeViewModel themeViewModel = ThemeViewModel();
  await themeViewModel.loadTheme();

  // Created on first launch, upgraded when the schema version goes up,
  // encrypted with a key kept in the Android Keystore
  final AppDatabase database = await AppDatabase.open(
    password: await DatabaseKey().read(),
  );
  // Closed in the background, reopened on resume
  DatabaseLifecycle(database).start();

  final AuthSessionViewModel authSession = AuthSessionViewModel(
    listenToFirebase: true,
  );

  runApp(
    QuizrenaApp(
      themeViewModel: themeViewModel,
      database: database,
      authSession: authSession,
    ),
  );
}

/// Root widget: exposes app-wide ViewModels to the tree, applies the selected
/// [ThemeMode], and wires all screens through [AppRouter].
class QuizrenaApp extends StatefulWidget {
  const QuizrenaApp({
    super.key,
    required this.themeViewModel,
    this.database,
    this.authSession,
    this.gameViewModel,
    this.initialRoute = AppRoutes.splash,
  });

  final ThemeViewModel themeViewModel;
  final AppDatabase? database;
  final AuthSessionViewModel? authSession;
  final GameViewModel? gameViewModel;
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
    return MultiProvider(
      providers: [
        if (widget.database != null)
          Provider<AppDatabase>.value(value: widget.database!),
        ChangeNotifierProvider<ThemeViewModel>.value(
          value: widget.themeViewModel,
        ),
        ChangeNotifierProvider<AuthSessionViewModel>.value(value: _authSession),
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
