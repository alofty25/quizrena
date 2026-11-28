
import 'package:flutter/material.dart';
import 'package:quizrena/views/screens/home/home_screen.dart';

void main() {
  runApp(const QuizrenaApp());
}

class QuizrenaApp extends StatefulWidget {
  const QuizrenaApp({super.key});

  @override
  State<QuizrenaApp> createState() => _QuizrenaAppState();
}

class _QuizrenaAppState extends State<QuizrenaApp> {
  bool isDarkMode = false;

  void toggleTheme() {
    setState(() {
      isDarkMode = !isDarkMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quiz Arena',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: HomeScreen(onToggleTheme: toggleTheme),
    );
  }
}
