import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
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
/// Reads the active question and its options (`A … B … C … D …`) aloud via
/// [TtsService] when auto-read is enabled, and stops immediately when the
/// player chooses an answer, skips, or leaves the screen.
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({
    super.key,
    this.questionText = _sampleQuestion,
    this.options = _sampleOptions,
    this.correctIndex = 1,
    this.question,
    this.ttsService,
    this.autoReadEnabled,
  });

  final String questionText;
  final List<String> options;
  final int correctIndex;
  final Question? question;
  final TtsService? ttsService;
  final bool? autoReadEnabled;

  /// Spec rule: answers sit in one column on phones and in a 2x2 grid on
  /// tablets or in landscape.
  static bool useTwoColumns(BoxConstraints constraints) {
    return constraints.maxWidth >= Breakpoints.tablet ||
        constraints.maxWidth > constraints.maxHeight;
  }

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen>
    with WidgetsBindingObserver {
  /// Widest the content grows on large tablets, so lines stay readable.
  static const double _maxContentWidth = 840;

  int? _selected;
  bool _revealed = false;
  bool _fiftyFiftyUsed = false;
  bool _skipUsed = false;
  final Set<int> _eliminated = <int>{};

  TtsService? _ttsService;
  bool _autoReadEnabled = true;
  bool _hasInitializedSpeech = false;

  String get _activeQuestionText =>
      widget.question?.question ?? widget.questionText;

  List<String> get _activeOptions => widget.question?.options ?? widget.options;

  int get _activeCorrectIndex =>
      widget.question?.correctOptionIndex ?? widget.correctIndex;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ttsService = widget.ttsService ?? _readOptional<TtsService>(context);
    final SettingsViewModel? settings = _watchOptional<SettingsViewModel>(
      context,
    );
    final bool nextAutoRead =
        widget.autoReadEnabled ?? settings?.autoReadQuestions ?? true;

    if (_hasInitializedSpeech && _autoReadEnabled && !nextAutoRead) {
      _stopSpeaking();
    }
    _autoReadEnabled = nextAutoRead;

    if (!_hasInitializedSpeech) {
      _hasInitializedSpeech = true;
      _scheduleSpeakIfEnabled();
    }
  }

  @override
  void didUpdateWidget(covariant QuestionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String oldQuestion =
        oldWidget.question?.question ?? oldWidget.questionText;
    final List<String> oldOptions =
        oldWidget.question?.options ?? oldWidget.options;

    if (oldWidget.ttsService != widget.ttsService) {
      _ttsService = widget.ttsService ?? _readOptional<TtsService>(context);
    }

    if (widget.autoReadEnabled != null &&
        widget.autoReadEnabled != _autoReadEnabled) {
      _autoReadEnabled = widget.autoReadEnabled!;
      if (!_autoReadEnabled) {
        _stopSpeaking();
      }
    }

    if (oldQuestion != _activeQuestionText ||
        !listEquals(oldOptions, _activeOptions)) {
      _selected = null;
      _revealed = false;
      _fiftyFiftyUsed = false;
      _skipUsed = false;
      _eliminated.clear();
      _stopSpeaking();
      _scheduleSpeakIfEnabled();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _stopSpeaking();
    }
  }

  @override
  void deactivate() {
    _stopSpeaking();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopSpeaking();
    super.dispose();
  }

  void _scheduleSpeakIfEnabled() {
    if (!_autoReadEnabled || _ttsService == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_autoReadEnabled || _selected != null || _revealed) {
        return;
      }
      _speakCurrentQuestion();
    });
  }

  void _speakCurrentQuestion() {
    final TtsService? tts = _ttsService;
    if (tts == null || !_autoReadEnabled) {
      return;
    }
    final String prompt = QuestionSpeechFormatter.format(
      question: _activeQuestionText,
      options: _activeOptions,
    );
    if (prompt.isNotEmpty) {
      unawaited(tts.speak(prompt));
    }
  }

  void _stopSpeaking() {
    final TtsService? tts = _ttsService;
    if (tts != null) {
      unawaited(tts.stop());
    }
  }

  AnswerState _stateFor(int index) {
    if (_eliminated.contains(index)) {
      return AnswerState.eliminated;
    }
    if (_revealed) {
      if (index == _activeCorrectIndex) {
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
    if (!_revealed) {
      _stopSpeaking();
    }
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

  void _onClose() {
    _stopSpeaking();
    Navigator.of(context).maybePop();
  }

  void _showResults() {
    _stopSpeaking();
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
          for (int i = 0; i < _activeOptions.length; i++)
            if (i != _activeCorrectIndex && i != _selected) i,
        ].take(2),
      );
    });
  }

  void _useSkip() {
    _stopSpeaking();
    setState(() {
      _skipUsed = true;
      _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final int firstLabel = 'A'.codeUnitAt(0);
    final List<String> options = _activeOptions;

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
                        onClose: _onClose,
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
                            QuestionCard(text: _activeQuestionText),
                            const SizedBox(height: AppSpacing.md),
                            AnswerOptionsLayout(
                              twoColumns: QuestionScreen.useTwoColumns(
                                constraints,
                              ),
                              children: <Widget>[
                                for (int i = 0; i < options.length; i++)
                                  AnswerOption(
                                    label: String.fromCharCode(firstLabel + i),
                                    text: options[i],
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

  static T? _readOptional<T>(BuildContext context) {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static T? _watchOptional<T>(BuildContext context) {
    try {
      return context.watch<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}
