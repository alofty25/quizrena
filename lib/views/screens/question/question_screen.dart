import 'package:flutter/material.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/question/widgets/answer_options_layout.dart';
import 'package:quizrena/views/screens/question/widgets/lifeline_bar.dart';
import 'package:quizrena/views/screens/question/widgets/question_card.dart';
import 'package:quizrena/views/screens/question/widgets/question_header.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/screens/results/sample_results.dart';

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
/// Layout only for now. The header values and the tap behavior below are
/// placeholders that the view model replaces later.
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({
    super.key,
    this.questionText = _sampleQuestion,
    this.options = _sampleOptions,
    this.correctIndex = 1,
  });

  final String questionText;
  final List<String> options;
  final int correctIndex;

  /// Spec rule: answers sit in one column on phones and in a 2x2 grid on
  /// tablets or in landscape.
  static bool useTwoColumns(BoxConstraints constraints) {
    return constraints.maxWidth >= Breakpoints.tablet ||
        constraints.maxWidth > constraints.maxHeight;
  }

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  /// Widest the content grows on large tablets, so lines stay readable.
  static const double _maxContentWidth = 840;

  int? _selected;
  bool _revealed = false;
  bool _fiftyFiftyUsed = false;
  bool _skipUsed = false;
  final Set<int> _eliminated = <int>{};

  AnswerState _stateFor(int index) {
    if (_eliminated.contains(index)) {
      return AnswerState.eliminated;
    }
    if (_revealed) {
      if (index == widget.correctIndex) {
        return AnswerState.correct;
      }
      if (index == _selected) {
        return AnswerState.wrong;
      }
    }
    if (index == _selected) {
      return AnswerState.selected;
    }
    return AnswerState.idle;
  }

  // Placeholder flow: the first tap selects, tapping the selected answer
  // again reveals it, and any tap after that starts over.
  void _onOptionTap(int index) {
    setState(() {
      if (_revealed) {
        _selected = null;
        _revealed = false;
        _fiftyFiftyUsed = false;
        _skipUsed = false;
        _eliminated.clear();
      } else if (_selected == index) {
        _revealed = true;
      } else {
        _selected = index;
      }
    });
  }

  void _showResults() {
    final records = buildSampleRecords();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(
          records: records,
          score: sampleScore(records),
          totalTimeSeconds: sampleTotalTime(records),
        ),
      ),
    );
  }

  void _useFiftyFifty() {
    setState(() {
      _fiftyFiftyUsed = true;
      _eliminated.addAll(
        <int>[
          for (int i = 0; i < widget.options.length; i++)
            if (i != widget.correctIndex && i != _selected) i,
        ].take(2),
      );
    });
  }

  void _useSkip() {
    setState(() {
      _skipUsed = true;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final int firstLabel = 'A'.codeUnitAt(0);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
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
                    // Only this area scrolls, so the header and lifelines
                    // stay visible and long text can never overflow.
                    Expanded(
                      child: SingleChildScrollView(
                        padding: AppSpacing.pagePadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            QuestionCard(text: widget.questionText),
                            const SizedBox(height: AppSpacing.md),
                            AnswerOptionsLayout(
                              twoColumns: QuestionScreen.useTwoColumns(
                                constraints,
                              ),
                              children: <Widget>[
                                for (int i = 0; i < widget.options.length; i++)
                                  AnswerOption(
                                    label: String.fromCharCode(firstLabel + i),
                                    text: widget.options[i],
                                    state: _stateFor(i),
                                    onTap: () => _onOptionTap(i),
                                  ),
                              ],
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              child: _revealed
                                  ? Padding(
                                      padding: const EdgeInsets.only(
                                        top: AppSpacing.lg,
                                      ),
                                      child: FilledButton.icon(
                                        onPressed: _showResults,
                                        icon: const Icon(Icons.emoji_events),
                                        label: const Text('See results'),
                                      ),
                                    )
                                  : const SizedBox(width: double.infinity),
                            ),
                          ],
                        ),
                      ),
                    ),
                    LifelineBar(
                      onFiftyFifty: _revealed || _fiftyFiftyUsed
                          ? null
                          : _useFiftyFifty,
                      onSkip: _revealed || _skipUsed ? null : _useSkip,
                      onMic: () {}, // voice answers are wired in a later task
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
