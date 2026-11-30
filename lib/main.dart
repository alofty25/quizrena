import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_theme.dart';
import 'package:quizrena/features/game_setup/models/game_mode.dart';
import 'package:quizrena/features/game_setup/views/game_setup_screen.dart';

void main() => runApp(const QuizArenaApp());

class QuizArenaApp extends StatelessWidget {
  const QuizArenaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quiz Arena',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: const GameSetupScreen(mode: GameMode.passAndPlay),
    );
  }
}