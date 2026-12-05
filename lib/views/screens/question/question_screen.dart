import 'package:flutter/material.dart';

/// Question screen (screen 4): the screen players spend most of their time on.
///
/// Layout only for now; game state is wired in by the view model later.
class QuestionScreen extends StatelessWidget {
  const QuestionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(child: Center(child: Text('Question'))),
    );
  }
}
