import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/game/game_state.dart';
import 'package:quizrena/core/layout/breakpoints.dart';
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/tts_service.dart';
import 'package:quizrena/core/services/voice_answer_parser.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/core/theme/app_spacing.dart';
import 'package:quizrena/data/models/match_answer_record.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/sample_data/sample_questions.dart';
import 'package:quizrena/routes/app_router.dart';
import 'package:quizrena/routes/app_routes.dart';
import 'package:quizrena/viewmodels/game_viewmodel.dart';
import 'package:quizrena/viewmodels/settings_viewmodel.dart';
import 'package:quizrena/views/screens/question/widgets/answer_option.dart';
import 'package:quizrena/views/screens/question/widgets/answer_options_layout.dart';
import 'package:quizrena/views/screens/question/widgets/lifeline_bar.dart';
import 'package:quizrena/views/screens/question/widgets/microphone_permission_dialog.dart';
import 'package:quizrena/views/screens/question/widgets/question_card.dart';
import 'package:quizrena/views/screens/question/widgets/question_header.dart';
import 'package:quizrena/views/screens/question/widgets/voice_status_banner.dart';
import 'package:quizrena/views/screens/results/results_screen.dart';
import 'package:quizrena/views/widgets/game_lifecycle_observer.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';

const String _sampleQuestion =
    'Which planet in the solar system has the most confirmed moons?';
const List<String> _sampleOptions = <String>[
  'Jupiter',
  'Saturn',
  'Uranus',
  'Neptune',
];

class QuestionScreen extends StatefulWidget {
  const QuestionScreen({
    super.key,
    this.playerName = 'Player 1',
    this.initialQuestions,
    this.questionText = _sampleQuestion,
    this.options = _sampleOptions,
    this.correctIndex = 1,
    this.question,
    this.ttsService,
    this.autoReadEnabled,
    this.speechService,
    this.permissionService,
  });

  final String playerName;
  final List<Question>? initialQuestions;
  final String questionText;
  final List<String> options;
  final int correctIndex;

  /// Single question to play when no [initialQuestions] are given.
  final Question? question;
  final TtsService? ttsService;
  final bool? autoReadEnabled;
  final SpeechRecognitionService? speechService;
  final MicrophonePermissionService? permissionService;

  static bool useTwoColumns(BoxConstraints constraints) {
    return constraints.maxWidth >= Breakpoints.tablet ||
        constraints.maxWidth > constraints.maxHeight;
  }

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen>
    with WidgetsBindingObserver {
  static const double _maxContentWidth = 840;
  static const String _notUnderstoodMessage =
      'Didn\'t catch that. Say "A", "option B", or a command.';

  GameViewModel? _ownedViewModel;
  late final GameViewModel _viewModel;
  int _lastObservedRecordCount = 0;
  bool _navigatedToResults = false;
  bool _showingLeaveDialog = false;

  TtsService? _ttsService;
  SpeechRecognitionService? _speechService;
  MicrophonePermissionService? _permissionService;
  bool _autoReadEnabled = true;
  bool _hasInitializedSpeech = false;

  Question? _readQuestion;
  int _readIndex = -1;

  bool _isListening = false;
  bool _userCancelledListening = false;
  bool _handledVoiceResult = false;
  String _partialTranscript = '';
  String? _voiceFeedback;
  bool _canRetryVoice = false;

  List<String> get _activeOptions =>
      _viewModel.currentQuestion?.options ?? const <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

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
        : widget.question != null
        ? <Question>[widget.question!]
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
      _syncQuestionSpeech();
    }
  }

  @override
  void didUpdateWidget(covariant QuestionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    if (_ownedViewModel != null && oldWidget.question != widget.question) {
      _viewModel.reset();
      _startFallbackGame();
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
    _viewModel.removeListener(_onViewModelChanged);
    _ownedViewModel?.dispose();
    super.dispose();
  }

  void _syncQuestionSpeech() {
    final Question? question = _viewModel.state == GameState.playing
        ? _viewModel.currentQuestion
        : null;
    if (identical(question, _readQuestion) &&
        _viewModel.currentIndex == _readIndex) {
      return;
    }

    final bool hadQuestion = _readQuestion != null;
    _readQuestion = question;
    _readIndex = _viewModel.currentIndex;

    if (hadQuestion) {
      _stopSpeaking();
      if (_isListening) {
        _cancelListening();
      }
      _clearVoiceState();
    }

    if (question != null) {
      _scheduleSpeakIfEnabled();
    }
  }

  void _scheduleSpeakIfEnabled() {
    if (!_autoReadEnabled || _ttsService == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_autoReadEnabled ||
          _viewModel.state != GameState.playing ||
          _viewModel.selectedOption != null) {
        return;
      }
      _speakCurrentQuestion();
    });
  }

  void _speakCurrentQuestion({bool force = false}) {
    final TtsService? tts = _ttsService;
    if (tts == null || (!force && !_autoReadEnabled)) {
      return;
    }
    // The voice only speaks English
    if (!force && (_viewModel.currentQuestion?.isShownInArabic ?? false)) {
      return;
    }
    final String prompt = QuestionSpeechFormatter.format(
      question: _viewModel.currentQuestion?.question ?? '',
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
    if (_viewModel.state != GameState.playing) {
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

    final List<String> options = _activeOptions;
    final VoiceAnswerMatch? match = VoiceAnswerParser.parseWithAlternates(
      candidates,
      options,
      eliminatedIndices: <int>{
        for (int i = 0; i < options.length; i++)
          if (_viewModel.eliminatedOptions.contains(options[i])) i,
      },
    );

    // An answer said exactly (like "Home Alone" or "Pass") wins over a
    // command that starts or ends with the same word
    final bool exactAnswer =
        match != null && match.kind != VoiceMatchKind.fuzzyText;
    final VoiceCommandAction? command = exactAnswer
        ? null
        : VoiceCommandParser.parseWithAlternates(
            candidates,
            screen: VoiceScreenContext.question,
          );

    if (command != null) {
      setState(() {
        _isListening = false;
        _partialTranscript = '';
      });
      _executeVoiceCommand(command);
      return;
    }

    setState(() {
      _isListening = false;
      _partialTranscript = '';
    });

    if (match != null) {
      _clearVoiceState();
      _onOptionTap(options[match.index]);
      return;
    }

    _showNotUnderstoodPrompt();
  }

  void _executeVoiceCommand(VoiceCommandAction action) {
    switch (action) {
      case VoiceCommandAction.repeatQuestion:
        _clearVoiceState();
        if (_ttsService == null) {
          _setVoiceFeedback(
            'Text-to-speech is not available right now.',
            canRetry: false,
          );
        } else {
          _speakCurrentQuestion(force: true);
        }
      case VoiceCommandAction.fiftyFifty:
        if (_viewModel.isFiftyFiftyAvailable &&
            (_viewModel.currentQuestion?.incorrectAnswers.length ?? 0) >= 2) {
          _clearVoiceState();
          _useFiftyFifty();
        } else {
          _setVoiceFeedback('50/50 is not available.', canRetry: false);
        }
      case VoiceCommandAction.skip:
        if (_viewModel.isSkipAvailable) {
          _clearVoiceState();
          _useSkip();
        } else {
          _setVoiceFeedback('Skip has already been used.', canRetry: false);
        }
      case VoiceCommandAction.home:
        _clearVoiceState();
        _onClose();
      case VoiceCommandAction.help:
        _clearVoiceState();
        VoiceCommandsHelpSheet.show(
          context,
          screen: VoiceScreenContext.question,
        );
      default:
        break;
    }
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

  void _onViewModelChanged() {
    if (!mounted) return;
    _syncQuestionSpeech();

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
      final String correctAnswer = last.question.inlineOption(
        last.question.correctAnswer,
      );
      final String message = last.wasTimedOut
          ? "Time's up! Correct answer: $correctAnswer"
          : last.wasSkipped
          ? 'Question skipped'
          : last.isCorrect
          ? 'Correct! +${last.pointsEarned} pts'
          : 'Wrong — Correct answer: $correctAnswer';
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
    if (_viewModel.eliminatedOptions.contains(option)) return;
    _stopSpeaking();
    if (_isListening) {
      _cancelListening();
    }
    _clearVoiceState();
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
    _stopSpeaking();
    _cancelListening();
    _clearVoiceState();
    _viewModel.skipQuestion();
  }

  void _onClose() {
    _stopSpeaking();
    _cancelListening();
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
    _stopSpeaking();
    _cancelListening();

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
    _stopSpeaking();
    _cancelListening();

    final List<MatchAnswerRecord> records = List<MatchAnswerRecord>.from(
      _viewModel.answerRecords,
    );
    final int score = _viewModel.score;
    final int totalTime = _viewModel.totalTimeTaken;
    final bool usedFiftyFifty = _viewModel.hasUsedFiftyFifty;
    final bool usedSkip = _viewModel.hasUsedSkip;
    final String? difficulty = records.isNotEmpty
        ? records.first.question.difficulty
        : null;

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
          usedFiftyFifty: usedFiftyFifty,
          usedSkip: usedSkip,
          difficulty: difficulty,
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
          usedFiftyFifty: usedFiftyFifty,
          usedSkip: usedSkip,
          difficulty: difficulty,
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
          final TextDirection? textDirection = activeQuestion.isShownInArabic
              ? TextDirection.rtl
              : null;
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
                            Expanded(
                              child: SingleChildScrollView(
                                padding: AppSpacing.pagePadding,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    QuestionCard(
                                      text: activeQuestion.displayQuestion,
                                      textDirection: textDirection,
                                      isTranslated:
                                          activeQuestion.translation != null,
                                    ),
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
                                            text: activeQuestion.displayOption(
                                              options[i],
                                            ),
                                            textDirection: textDirection,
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
                            VoiceStatusBanner(
                              isListening: _isListening,
                              partialTranscript: _partialTranscript,
                              feedbackMessage: _voiceFeedback,
                              onStop: _stopListeningByUser,
                              onRetry: _canRetryVoice ? _onMicTap : null,
                              onHelp: () => VoiceCommandsHelpSheet.show(
                                context,
                                screen: VoiceScreenContext.question,
                              ),
                              onDismiss: _clearVoiceState,
                            ),
                            LifelineBar(
                              onFiftyFifty: canFiftyFifty
                                  ? _useFiftyFifty
                                  : null,
                              onSkip: canSkip ? _useSkip : null,
                              onMic: isFinished ? null : _onMicTap,
                              onMicLongPress: () => VoiceCommandsHelpSheet.show(
                                context,
                                screen: VoiceScreenContext.question,
                              ),
                              isListening: _isListening,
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
