import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/core/services/voice_answer_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/question/widgets/answer_options_layout.dart';
import 'package:quizrena/views/screens/question/widgets/lifeline_bar.dart';
import 'package:quizrena/views/screens/question/widgets/microphone_permission_dialog.dart';
import 'package:quizrena/views/screens/question/widgets/question_card.dart';
import 'package:quizrena/views/screens/question/widgets/question_header.dart';
import 'package:quizrena/views/screens/question/widgets/voice_status_banner.dart';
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
/// [TtsService] when auto-read is enabled, stops immediately when the player
/// answers, skips, or leaves, and supports answering by voice via
/// [SpeechRecognitionService].
class QuestionScreen extends StatefulWidget {
  const QuestionScreen({
    super.key,
    this.questionText = _sampleQuestion,
    this.options = _sampleOptions,
    this.correctIndex = 1,
    this.question,
    this.ttsService,
    this.autoReadEnabled,
    this.speechService,
    this.permissionService,
  });

  final String questionText;
  final List<String> options;
  final int correctIndex;
  final Question? question;
  final TtsService? ttsService;
  final bool? autoReadEnabled;
  final SpeechRecognitionService? speechService;
  final MicrophonePermissionService? permissionService;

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
  static const String _notUnderstoodMessage =
      'Didn\'t catch that. Say "A", "option B", or the answer text.';

  int? _selected;
  bool _revealed = false;
  bool _fiftyFiftyUsed = false;
  bool _skipUsed = false;
  final Set<int> _eliminated = <int>{};

  TtsService? _ttsService;
  SpeechRecognitionService? _speechService;
  MicrophonePermissionService? _permissionService;

  bool _autoReadEnabled = true;
  bool _hasInitializedSpeech = false;

  bool _isListening = false;
  bool _userCancelledListening = false;
  bool _handledVoiceResult = false;
  String _partialTranscript = '';
  String? _voiceFeedback;
  bool _canRetryVoice = false;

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
    _speechService =
        widget.speechService ??
        _readOptional<SpeechRecognitionService>(context);
    _permissionService =
        widget.permissionService ??
        _readOptional<MicrophonePermissionService>(context);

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
    if (oldWidget.speechService != widget.speechService) {
      _speechService =
          widget.speechService ??
          _readOptional<SpeechRecognitionService>(context);
    }
    if (oldWidget.permissionService != widget.permissionService) {
      _permissionService =
          widget.permissionService ??
          _readOptional<MicrophonePermissionService>(context);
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
      _clearVoiceState();
      _cancelListening();
      _stopSpeaking();
      _scheduleSpeakIfEnabled();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _stopSpeaking();
      _cancelListening();
    }
  }

  @override
  void deactivate() {
    _stopSpeaking();
    _cancelListening();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopSpeaking();
    _cancelListening();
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

  Future<void> _onMicTap() async {
    if (_revealed) {
      return;
    }
    if (_isListening) {
      await _stopListeningByUser();
      return;
    }

    final SpeechRecognitionService? speech = _speechService;
    if (speech == null) {
      _setVoiceFeedback(
        'Speech recognition is not available right now.',
        canRetry: false,
      );
      return;
    }

    _stopSpeaking();
    _clearVoiceState();

    final bool hasPermission = await _ensureMicrophonePermission();
    if (!mounted || !hasPermission) {
      return;
    }

    _userCancelledListening = false;
    _handledVoiceResult = false;
    setState(() {
      _isListening = true;
      _partialTranscript = '';
    });

    final bool started = await speech.startListening(
      onResult: _onSpeechResult,
      onListeningChanged: _onListeningChanged,
      onError: _onSpeechError,
    );

    if (!mounted) {
      return;
    }
    if (!started && _isListening) {
      setState(() => _isListening = false);
    }
  }

  Future<bool> _ensureMicrophonePermission() async {
    final MicrophonePermissionService? permissions = _permissionService;
    if (permissions == null) {
      return true;
    }

    final MicrophonePermissionState current = await permissions.checkStatus();
    if (!mounted) {
      return false;
    }

    switch (current) {
      case MicrophonePermissionState.granted:
        return true;
      case MicrophonePermissionState.permanentlyDenied:
        await _promptOpenSettings(permissions);
        return false;
      case MicrophonePermissionState.denied:
        final bool shouldRequest =
            await MicrophonePermissionDialog.showRationale(context);
        if (!mounted || !shouldRequest) {
          return false;
        }
        final MicrophonePermissionState requested = await permissions
            .requestPermission();
        if (!mounted) {
          return false;
        }
        if (requested == MicrophonePermissionState.granted) {
          return true;
        }
        if (requested == MicrophonePermissionState.permanentlyDenied) {
          await _promptOpenSettings(permissions);
        } else {
          _setVoiceFeedback(
            'Microphone access is needed to answer by voice.',
            canRetry: false,
          );
        }
        return false;
    }
  }

  Future<void> _promptOpenSettings(
    MicrophonePermissionService permissions,
  ) async {
    final bool open = await MicrophonePermissionDialog.showSettingsPrompt(
      context,
    );
    if (open) {
      await permissions.openSettings();
    }
  }

  void _onSpeechResult(SpeechTranscript transcript) {
    if (!mounted || _handledVoiceResult) {
      return;
    }

    if (!transcript.isFinal) {
      setState(() => _partialTranscript = transcript.words);
      return;
    }

    _applyFinalTranscript(transcript);
  }

  void _onListeningChanged(bool listening) {
    if (!mounted) {
      return;
    }
    if (!listening && _isListening) {
      if (_userCancelledListening || _handledVoiceResult) {
        setState(() => _isListening = false);
        return;
      }

      if (_partialTranscript.trim().isNotEmpty) {
        _applyFinalTranscript(
          SpeechTranscript(words: _partialTranscript, isFinal: true),
        );
      } else {
        setState(() => _isListening = false);
        _showNotUnderstoodPrompt();
      }
    }
  }

  void _onSpeechError(SpeechFailureReason reason, String message) {
    if (!mounted || _userCancelledListening || _handledVoiceResult) {
      return;
    }
    setState(() => _isListening = false);
    switch (reason) {
      case SpeechFailureReason.permissionDenied:
        _setVoiceFeedback(
          'Microphone permission is required for voice answers.',
          canRetry: false,
        );
      case SpeechFailureReason.unavailable:
        _setVoiceFeedback(
          'Speech recognition is not available on this device.',
          canRetry: false,
        );
      case SpeechFailureReason.noMatch:
      case SpeechFailureReason.timeout:
      case SpeechFailureReason.error:
        _showNotUnderstoodPrompt();
    }
  }

  void _applyFinalTranscript(SpeechTranscript transcript) {
    _handledVoiceResult = true;
    final List<String> candidates = <String>[
      transcript.words,
      ...transcript.alternates,
    ];
    final VoiceAnswerMatch? match = VoiceAnswerParser.parseWithAlternates(
      candidates,
      _activeOptions,
      eliminatedIndices: _eliminated,
    );

    setState(() {
      _isListening = false;
      _partialTranscript = '';
    });

    if (match != null) {
      _clearVoiceState();
      _onOptionTap(match.index);
      return;
    }

    _showNotUnderstoodPrompt();
  }

  Future<void> _stopListeningByUser() async {
    final SpeechRecognitionService? speech = _speechService;
    if (speech != null) {
      await speech.stopListening();
    }
    if (!mounted) {
      return;
    }
    if (_isListening && !_handledVoiceResult) {
      if (_partialTranscript.trim().isNotEmpty) {
        _applyFinalTranscript(
          SpeechTranscript(words: _partialTranscript, isFinal: true),
        );
      } else {
        _userCancelledListening = true;
        setState(() {
          _isListening = false;
          _partialTranscript = '';
        });
      }
    }
  }

  void _cancelListening() {
    _userCancelledListening = true;
    _isListening = false;
    final SpeechRecognitionService? speech = _speechService;
    if (speech != null) {
      unawaited(speech.cancelListening());
    }
  }

  void _showNotUnderstoodPrompt() {
    _setVoiceFeedback(_notUnderstoodMessage, canRetry: true);
  }

  void _setVoiceFeedback(String message, {required bool canRetry}) {
    if (!mounted) {
      return;
    }
    setState(() {
      _voiceFeedback = message;
      _canRetryVoice = canRetry;
    });
  }

  void _clearVoiceState() {
    if (_voiceFeedback == null &&
        !_canRetryVoice &&
        _partialTranscript.isEmpty) {
      return;
    }
    setState(() {
      _voiceFeedback = null;
      _canRetryVoice = false;
      _partialTranscript = '';
    });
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

  // Shared answer selection handler used by both option taps and voice input.
  // Placeholder flow: the first tap selects, tapping the selected answer
  // again reveals it, and any tap after that starts over.
  void _onOptionTap(int index) {
    if (_eliminated.contains(index)) {
      return;
    }
    if (!_revealed) {
      _stopSpeaking();
    }
    if (_isListening) {
      _cancelListening();
    }
    _clearVoiceState();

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
    _cancelListening();
    Navigator.of(context).maybePop();
  }

  void _showResults() {
    _stopSpeaking();
    _cancelListening();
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
    _cancelListening();
    _clearVoiceState();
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
                    VoiceStatusBanner(
                      isListening: _isListening,
                      partialTranscript: _partialTranscript,
                      feedbackMessage: _voiceFeedback,
                      onStop: _stopListeningByUser,
                      onRetry: _canRetryVoice ? _onMicTap : null,
                      onDismiss: _clearVoiceState,
                    ),
                    LifelineBar(
                      onFiftyFifty: _revealed || _fiftyFiftyUsed
                          ? null
                          : _useFiftyFifty,
                      onSkip: _revealed || _skipUsed ? null : _useSkip,
                      onMic: _revealed ? null : _onMicTap,
                      isListening: _isListening,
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
