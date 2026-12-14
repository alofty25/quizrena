import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/voice_command_parser.dart';
import 'package:quizrena/views/screens/question/widgets/microphone_permission_dialog.dart';
import 'package:quizrena/views/widgets/voice_commands_help_sheet.dart';

class VoiceCommandButton extends StatefulWidget {
  const VoiceCommandButton({
    super.key,
    required this.screen,
    required this.onCommand,
    this.compact = false,
    this.speechService,
    this.permissionService,
  });

  final VoiceScreenContext screen;
  final FutureOr<void> Function(VoiceCommandAction action) onCommand;
  final bool compact;
  final SpeechRecognitionService? speechService;
  final MicrophonePermissionService? permissionService;

  @override
  State<VoiceCommandButton> createState() => _VoiceCommandButtonState();
}

class _VoiceCommandButtonState extends State<VoiceCommandButton> {
  SpeechRecognitionService? _speechService;
  MicrophonePermissionService? _permissionService;
  bool _isListening = false;
  bool _handledResult = false;
  bool _userCancelled = false;
  String _partialTranscript = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _speechService =
        widget.speechService ??
            _readOptional<SpeechRecognitionService>(context);
    _permissionService =
        widget.permissionService ??
            _readOptional<MicrophonePermissionService>(context);
  }

  @override
  void didUpdateWidget(covariant VoiceCommandButton oldWidget) {
    super.didUpdateWidget(oldWidget);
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
  }

  @override
  void deactivate() {
    _cancelListening();
    super.deactivate();
  }

  @override
  void dispose() {
    _cancelListening();
    super.dispose();
  }

  Future<void> _onTap() async {
    if (_isListening) {
      await _stopListening();
      return;
    }

    final SpeechRecognitionService? speech = _speechService;
    if (speech == null) {
      _showMessage('Speech recognition is not available right now.');
      return;
    }

    final bool hasPermission = await _ensurePermission();
    if (!mounted || !hasPermission) {
      return;
    }

    _userCancelled = false;
    _handledResult = false;
    setState(() {
      _isListening = true;
      _partialTranscript = '';
    });

    _showMessage('Listening... say a command or "help"');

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
      _showMessage('Could not start speech recognition.');
    }
  }

  Future<bool> _ensurePermission() async {
    final MicrophonePermissionService? permissions = _permissionService;
    if (permissions == null) {
      return true;
    }
    final MicrophonePermissionState status = await permissions.checkStatus();
    if (!mounted) {
      return false;
    }

    switch (status) {
      case MicrophonePermissionState.granted:
        return true;
      case MicrophonePermissionState.permanentlyDenied:
        final bool open = await MicrophonePermissionDialog.showSettingsPrompt(
          context,
        );
        if (open) {
          await permissions.openSettings();
        }
        return false;
      case MicrophonePermissionState.denied:
        final bool allow = await MicrophonePermissionDialog.showRationale(
          context,
        );
        if (!mounted || !allow) {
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
          final bool open = await MicrophonePermissionDialog.showSettingsPrompt(
            context,
          );
          if (open) {
            await permissions.openSettings();
          }
        } else {
          _showMessage('Microphone access is needed for voice commands.');
        }
        return false;
    }
  }

  void _onSpeechResult(SpeechTranscript transcript) {
    if (!mounted || _handledResult) {
      return;
    }
    if (!transcript.isFinal) {
      setState(() => _partialTranscript = transcript.words);
      return;
    }
    _applyTranscript(transcript);
  }

  void _onListeningChanged(bool listening) {
    if (!mounted || listening || !_isListening) {
      return;
    }
    if (_userCancelled || _handledResult) {
      setState(() => _isListening = false);
      return;
    }
    if (_partialTranscript.trim().isNotEmpty) {
      _applyTranscript(
        SpeechTranscript(words: _partialTranscript, isFinal: true),
      );
    } else {
      setState(() => _isListening = false);
      _showUnrecognizedPrompt();
    }
  }

  void _onSpeechError(SpeechFailureReason reason, String message) {
    if (!mounted || _userCancelled || _handledResult) {
      return;
    }
    setState(() => _isListening = false);
    switch (reason) {
      case SpeechFailureReason.permissionDenied:
        _showMessage('Microphone permission is required for voice commands.');
      case SpeechFailureReason.unavailable:
        _showMessage('Speech recognition is not available on this device.');
      case SpeechFailureReason.noMatch:
      case SpeechFailureReason.timeout:
      case SpeechFailureReason.error:
        _showUnrecognizedPrompt();
    }
  }

  void _applyTranscript(SpeechTranscript transcript) {
    _handledResult = true;
    final List<String> candidates = <String>[
      transcript.words,
      ...transcript.alternates,
    ];
    final VoiceCommandAction? action =
    VoiceCommandParser.parseWithAlternates(
      candidates,
      screen: widget.screen,
    );

    setState(() {
      _isListening = false;
      _partialTranscript = '';
    });

    if (action == null) {
      _showUnrecognizedPrompt();
      return;
    }

    if (action == VoiceCommandAction.help) {
      VoiceCommandsHelpSheet.show(context, screen: widget.screen);
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    widget.onCommand(action);
  }

  Future<void> _stopListening() async {
    final SpeechRecognitionService? speech = _speechService;
    if (speech != null) {
      await speech.stopListening();
    }
    if (!mounted) {
      return;
    }
    if (_isListening && !_handledResult) {
      if (_partialTranscript.trim().isNotEmpty) {
        _applyTranscript(
          SpeechTranscript(words: _partialTranscript, isFinal: true),
        );
      } else {
        _userCancelled = true;
        setState(() {
          _isListening = false;
          _partialTranscript = '';
        });
      }
    }
  }

  void _cancelListening() {
    _userCancelled = true;
    _isListening = false;
    final SpeechRecognitionService? speech = _speechService;
    if (speech != null) {
      unawaited(speech.cancelListening());
    }
  }

  void _showUnrecognizedPrompt() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Command not recognized.'),
          action: SnackBarAction(
            label: 'Commands',
            onPressed: () =>
                VoiceCommandsHelpSheet.show(context, screen: widget.screen),
          ),
        ),
      );
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String tooltip = _isListening
        ? 'Stop listening'
        : 'Voice command (hold for help)';

    if (widget.compact) {
      return GestureDetector(
        onLongPress: () =>
            VoiceCommandsHelpSheet.show(context, screen: widget.screen),
        child: IconButton(
          onPressed: _onTap,
          tooltip: tooltip,
          icon: Icon(
            _isListening ? Icons.stop_rounded : Icons.mic_rounded,
            color: _isListening ? scheme.error : null,
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: () =>
          VoiceCommandsHelpSheet.show(context, screen: widget.screen),
      child: FloatingActionButton(
        heroTag: 'voice_command_${widget.screen.name}',
        onPressed: _onTap,
        tooltip: tooltip,
        backgroundColor: _isListening ? scheme.errorContainer : null,
        foregroundColor: _isListening ? scheme.onErrorContainer : null,
        child: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded),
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
}