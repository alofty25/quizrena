import 'package:flutter/material.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/question/widgets/lifeline_bar.dart';
import 'package:quizrena/views/screens/question/widgets/question_card.dart';
import 'package:quizrena/views/screens/question/widgets/question_header.dart';

const String _sampleQuestion =
    'Which planet in the solar system has the most confirmed moons?';
const List<String> _sampleOptions = <String>[
  'Jupiter',
  'Saturn',
  'Uranus',
  'Neptune',
];

/// Question screen (screen 4): the screen players spend most of their time on.
///
/// Layout only for now; game state is wired in by the view model later.
class QuestionScreen extends StatelessWidget {
  const QuestionScreen({
    super.key,
    this.questionText = _sampleQuestion,
    this.options = _sampleOptions,
  });

  final String questionText;
  final List<String> options;

  @override
  Widget build(BuildContext context) {
    final int firstLabel = 'A'.codeUnitAt(0);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: QuestionHeader(
                playerName: 'Player 1',
                questionNumber: 3,
                totalQuestions: 10,
                score: 120,
                remainingSeconds: 18,
                totalSeconds: 30,
                onClose: () => Navigator.of(context).maybePop(),
              ),
            ),
            // Only this area scrolls, so the header stays visible and long
            // questions or answers can never overflow.
            Expanded(
              child: SingleChildScrollView(
                padding: AppSpacing.pagePadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    QuestionCard(text: questionText),
                    const SizedBox(height: AppSpacing.md),
                    for (int i = 0; i < options.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: AppSpacing.sm),
                      AnswerOption(
                        label: String.fromCharCode(firstLabel + i),
                        text: options[i],
                        onTap: () {},
                      ),
                    ],
                  ],
                ),
              ),
            ),
            LifelineBar(
              onFiftyFifty: () {},
              onSkip: () {},
              onMic: () {}, // voice answers are wired in a later task
            ),
          ],
        ),
      ),
    );
  }
}
