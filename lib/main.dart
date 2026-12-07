import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'viewmodels/theme_viewmodel.dart';

import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'views/screens/splash_auth/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Load the persisted theme before the first frame so the app starts in
  // the saved mode — avoids a light/dark flash on startup.
  final ThemeViewModel themeViewModel = ThemeViewModel();
  await themeViewModel.loadTheme();

  runApp(QuizrenaApp(themeViewModel: themeViewModel));
}

/// Root widget: exposes [ThemeViewModel] to the tree and applies the
/// selected [ThemeMode] to the [MaterialApp].
class QuizrenaApp extends StatelessWidget {
  const QuizrenaApp({super.key, required this.themeViewModel});

  final ThemeViewModel themeViewModel;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ThemeViewModel>.value(
      value: themeViewModel,
      child: Consumer<ThemeViewModel>(
        builder: (BuildContext context, ThemeViewModel viewModel, _) {
          return MaterialApp(
            title: 'Quizrena',
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: viewModel.themeMode,
            // TODO: Replace with Splash/Router once navigation is implemented.
            home: const LoginScreen(),
          );
        },
      ),
    );
  }
}
