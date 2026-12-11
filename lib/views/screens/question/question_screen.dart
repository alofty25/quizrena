import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/game/game_state.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/sample_data/sample_questions.dart';
import 'package:quizrena/routes/app_router.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/question/widgets/answer_options_layout.dart';
import 'package:quizrena/views/screens/question/widgets/lifeline_bar.dart';
import 'package:quizrena/views/screens/question/widgets/question_card.dart';
import 'package:quizrena/views/screens/question/widgets/question_header.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/widgets/game_lifecycle_observer.dart';

const String _sampleQuestion =
    'Which planet in the solar system has the most confirmed moons?';
const List<String> _sampleOptions = <String>[
  'Jupiter',
  'Saturn',
  'Uranus',
  'Neptune',
];

/// Question screen (screen 4): displays the active question from
/// [GameViewModel], wires the rotation-safe countdown timer and app-lifecycle
/// pause/resume observer, handles option selection/submission and lifelines,
/// and transitions to [ResultsScreen] when the match finishes.
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({
    super.key,
    this.playerName = 'Player 1',
    this.initialQuestions,
    this.questionText = _sampleQuestion,
    this.options = _sampleOptions,
    this.correctIndex = 1,
  });

  final String playerName;
  final List<Question>? initialQuestions;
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

  GameViewModel? _ownedViewModel;
  late final GameViewModel _viewModel;
  int _lastObservedRecordCount = 0;
  bool _navigatedToResults = false;
  bool _showingLeaveDialog = false;

  @override
  void initState() {
    super.initState();
    final GameViewModel? provided = Provider.of<GameViewModel?>(
      context,
      listen: false,
    );
    if (provided != null) {
      _viewModel = provided;
    } else {
      _ownedViewModel = GameViewModel(enableAutoTimer: false);
      _viewModel = _ownedViewModel!;
    }

    if (_viewModel.state != GameState.playing) {
      if (_ownedViewModel != null) {
        _startFallbackGame();
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _viewModel.state != GameState.playing) {
            _startFallbackGame();
          }
        });
      }
    }

    _lastObservedRecordCount = _viewModel.answerRecords.length;
    _viewModel.addListener(_onViewModelChanged);
  }

  void _startFallbackGame() {
    final List<Question> questions =
        widget.initialQuestions != null && widget.initialQuestions!.isNotEmpty
        ? widget.initialQuestions!
        : <Question>[
            buildInlineQuestion(
              questionText: widget.questionText,
              options: widget.options,
              correctIndex: widget.correctIndex,
            ),
          ];
    if (_viewModel.state == GameState.finished) {
      _viewModel.reset();
    }
    _viewModel.startGame(questions: questions);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onViewModelChanged);
    _ownedViewModel?.dispose();
    super.dispose();
  }

  void _onViewModelChanged() {
    if (!mounted) return;

    final int recordCount = _viewModel.answerRecords.length;
    if (_viewModel.state == GameState.finished) {
      _lastObservedRecordCount = recordCount;
      _openResults();
      return;
    }

    if (recordCount < _lastObservedRecordCount) {
      _lastObservedRecordCount = recordCount;
      return;
    }

    if (recordCount > _lastObservedRecordCount) {
      _lastObservedRecordCount = recordCount;
      final MatchAnswerRecord last = _viewModel.answerRecords.last;
      final String message = last.wasTimedOut
          ? "Time's up! Correct answer: ${last.question.correctAnswer}"
          : last.wasSkipped
          ? 'Question skipped'
          : last.isCorrect
          ? 'Correct! +${last.pointsEarned} pts'
          : 'Wrong — Correct answer: ${last.question.correctAnswer}';

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(milliseconds: 1200),
          ),
        );
    }
  }

  AnswerState _stateFor(String option) {
    if (_viewModel.eliminatedOptions.contains(option)) {
      return AnswerState.eliminated;
    }
    if (_viewModel.selectedOption == option) {
      return AnswerState.selected;
    }
    return AnswerState.idle;
  }

  void _onOptionTap(String option) {
    if (_viewModel.state != GameState.playing) return;
    if (_viewModel.selectedOption == option) {
      _submitSelectedAnswer();
    } else {
      _viewModel.selectOption(option);
    }
  }

  void _submitSelectedAnswer() {
    if (_viewModel.state != GameState.playing ||
        _viewModel.selectedOption == null) {
      return;
    }
    _viewModel.submitSelectedAnswer();
  }

  void _useFiftyFifty() {
    if (_viewModel.state != GameState.playing ||
        !_viewModel.isFiftyFiftyAvailable) {
      return;
    }
    _viewModel.useFiftyFifty();
  }

  void _useSkip() {
    if (_viewModel.state != GameState.playing || !_viewModel.isSkipAvailable) {
      return;
    }
    _viewModel.skipQuestion();
  }

  void _onClose() {
    if (_viewModel.state == GameState.playing) {
      _confirmLeaveGame();
      return;
    }
    _exitScreen();
  }

  Future<void> _confirmLeaveGame() async {
    if (_showingLeaveDialog || !mounted) return;
    if (_viewModel.state != GameState.playing) {
      _exitScreen();
      return;
    }

    _showingLeaveDialog = true;
    final bool wasRunning = !_viewModel.isPaused;
    if (wasRunning) {
      _viewModel.pauseTimer();
    }

    final bool? leave = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.exit_to_app_rounded),
          title: const Text('Leave game?'),
          content: const Text('Your current match progress will be lost.'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep playing'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Leave'),
            ),
          ],
        );
      },
    );

    _showingLeaveDialog = false;
    if (!mounted) return;

    if (leave == true) {
      _viewModel.reset();
      _exitScreen();
    } else if (wasRunning && _viewModel.state == GameState.playing) {
      _viewModel.resumeTimer();
    }
  }

  void _exitScreen() {
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      AppRouter.goHome(context);
    }
  }

  void _openResults() {
    if (_navigatedToResults || !mounted) return;
    _navigatedToResults = true;
    final List<MatchAnswerRecord> records = List<MatchAnswerRecord>.from(
      _viewModel.answerRecords,
    );
    final int score = _viewModel.score;
    final int totalTime = _viewModel.totalTimeTaken;

    final bool hasNamedRoutes =
        context.findAncestorWidgetOfExactType<MaterialApp>()?.onGenerateRoute !=
        null;

    if (hasNamedRoutes) {
      Navigator.of(context).pushReplacementNamed<void, void>(
        AppRoutes.results,
        arguments: ResultsRouteArgs(
          records: records,
          score: score,
          totalTimeSeconds: totalTime,
          playerName: widget.playerName,
        ),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(
          records: records,
          score: score,
          totalTimeSeconds: totalTime,
          playerName: widget.playerName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int firstLabel = 'A'.codeUnitAt(0);

    return GameLifecycleObserver(
      viewModel: _viewModel,
      child: ListenableBuilder(
        listenable: _viewModel,
        builder: (BuildContext context, _) {
          final bool isFinished = _viewModel.state == GameState.finished;
          final Question? activeQuestion =
              _viewModel.currentQuestion ??
              (_viewModel.answerRecords.isNotEmpty
                  ? _viewModel.answerRecords.last.question
                  : null);

          if (activeQuestion == null) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final List<String> options = activeQuestion.options;
          final int totalQuestions = _viewModel.questions.length;
          final int questionNumber = isFinished
              ? totalQuestions
              : _viewModel.currentIndex + 1;
          final bool canFiftyFifty =
              !isFinished &&
              _viewModel.isFiftyFiftyAvailable &&
              activeQuestion.incorrectAnswers.length >= 2;
          final bool canSkip = !isFinished && _viewModel.isSkipAvailable;

          return PopScope(
            canPop: isFinished,
            onPopInvokedWithResult: (bool didPop, _) {
              if (!didPop) {
                _confirmLeaveGame();
              }
            },
            child: Scaffold(
              body: SafeArea(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: _maxContentWidth,
                        ),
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
                                playerName: widget.playerName,
                                questionNumber: questionNumber,
                                totalQuestions: totalQuestions,
                                score: _viewModel.score,
                                remainingSeconds: _viewModel.remainingSeconds,
                                totalSeconds: _viewModel.secondsPerQuestion,
                                progress: _viewModel.remainingProgress,
                                isPaused: _viewModel.isPaused,
                                onClose: _onClose,
                              ),
                            ),
                            // Only this area scrolls, so the header and lifelines
                            // stay visible and long text can never overflow.
                            Expanded(
                              child: SingleChildScrollView(
                                padding: AppSpacing.pagePadding,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    QuestionCard(text: activeQuestion.question),
                                    const SizedBox(height: AppSpacing.md),
                                    AnswerOptionsLayout(
                                      twoColumns: QuestionScreen.useTwoColumns(
                                        constraints,
                                      ),
                                      children: <Widget>[
                                        for (int i = 0; i < options.length; i++)
                                          AnswerOption(
                                            label: String.fromCharCode(
                                              firstLabel + i,
                                            ),
                                            text: options[i],
                                            state: _stateFor(options[i]),
                                            onTap: isFinished
                                                ? null
                                                : () =>
                                                      _onOptionTap(options[i]),
                                          ),
                                      ],
                                    ),
                                    AnimatedSize(
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      curve: Curves.easeOutCubic,
                                      child:
                                          !isFinished &&
                                              _viewModel.selectedOption != null
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                top: AppSpacing.lg,
                                              ),
                                              child: FilledButton.icon(
                                                onPressed:
                                                    _submitSelectedAnswer,
                                                icon: const Icon(
                                                  Icons.check_rounded,
                                                ),
                                                label: const Text(
                                                  'Submit answer',
                                                ),
                                              ),
                                            )
                                          : const SizedBox(
                                              width: double.infinity,
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            LifelineBar(
                              onFiftyFifty: canFiftyFifty
                                  ? _useFiftyFifty
                                  : null,
                              onSkip: canSkip ? _useSkip : null,
                              onMic: () {}, // voice answers are wired in a later task
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
