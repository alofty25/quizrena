import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/datasources/local/app_database.dart';
import 'data/datasources/local/database_key.dart';
import 'data/datasources/local/database_lifecycle.dart';
import 'data/datasources/remote/trivia_api.dart';
import 'data/repositories/trivia_repository.dart';
import 'viewmodels/theme_viewmodel.dart';
import 'views/screens/splash_auth/splash_screen.dart';

import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';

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

  runApp(QuizrenaApp(themeViewModel: themeViewModel, database: database));
}

/// Root widget: exposes [ThemeViewModel] to the tree and applies the
/// selected [ThemeMode] to the [MaterialApp].
class QuizrenaApp extends StatelessWidget {
  const QuizrenaApp({
    super.key,
    required this.themeViewModel,
    required this.database,
  });

  final ThemeViewModel themeViewModel;
  final AppDatabase database;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>.value(value: database),
        Provider<TriviaRepository?>(
          create: (_) => TriviaRepository(database: database, api: TriviaApi()),
        ),
        ChangeNotifierProvider<ThemeViewModel>.value(value: themeViewModel),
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
