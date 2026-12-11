import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'speech_recognition_service.dart';

/// [SpeechRecognitionService] backed by the `speech_to_text` plugin.
///
/// Forwards status and error callbacks from [SpeechToText.initialize] to the
/// currently active session listeners so multiple screens/attempts work across
/// the lifetime of the singleton plugin.
class SpeechToTextService implements SpeechRecognitionService {
  SpeechToTextService({SpeechToText? speechToText})
    : _speech = speechToText ?? SpeechToText();

  final SpeechToText _speech;

  bool _initialized = false;
  bool _disposed = false;
  bool _listening = false;

  void Function(bool isListening)? _onListeningChanged;
  void Function(SpeechFailureReason reason, String message)? _onError;

  @override
  bool get isListening => _listening && _speech.isListening;

  @override
  Future<bool> initialize() async {
    if (_disposed) {
      return false;
    }
    if (_initialized && _speech.isAvailable) {
      return true;
    }
    try {
      _initialized = await _speech.initialize(
        onStatus: _handleStatus,
        onError: _handleError,
      );
      return _initialized;
    } on MissingPluginException catch (error) {
      debugPrint('Speech recognition unavailable on this platform: $error');
      return false;
    } on PlatformException catch (error) {
      debugPrint('Speech recognition initialization error: $error');
      return false;
    }
  }

  @override
  Future<bool> startListening({
    required void Function(SpeechTranscript transcript) onResult,
    void Function(bool isListening)? onListeningChanged,
    void Function(SpeechFailureReason reason, String message)? onError,
    Duration listenFor = const Duration(seconds: 8),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (_disposed) {
      return false;
    }

    _onListeningChanged = onListeningChanged;
    _onError = onError;

    final bool ready = await initialize();
    if (!ready || _disposed) {
      _setListening(false);
      _onError?.call(
        SpeechFailureReason.unavailable,
        'Speech recognition is not available on this device.',
      );
      return false;
    }

    if (_speech.isListening) {
      await cancelListening();
    }

    try {
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) {
          if (_disposed) {
            return;
          }
          final List<String> alternates = result.alternates
              .map((SpeechRecognitionWords alt) => alt.recognizedWords)
              .where((String w) => w.trim().isNotEmpty)
              .toList(growable: false);

          onResult(
            SpeechTranscript(
              words: result.recognizedWords,
              isFinal: result.finalResult,
              alternates: alternates,
            ),
          );
          if (result.finalResult) {
            _setListening(false);
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          partialResults: true,
          cancelOnError: true,
          listenFor: listenFor,
          pauseFor: pauseFor,
        ),
      );
      _setListening(true);
      return true;
    } on MissingPluginException catch (error) {
      debugPrint('Speech listen unavailable: $error');
      _setListening(false);
      _onError?.call(
        SpeechFailureReason.unavailable,
        'Speech recognition is not available on this device.',
      );
      return false;
    } on PlatformException catch (error) {
      debugPrint('Speech listen platform error: $error');
      _setListening(false);
      _onError?.call(
        SpeechFailureReason.error,
        error.message ?? 'Could not start speech recognition.',
      );
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    _setListening(false);
    try {
      await _speech.stop();
    } on MissingPluginException {
      // Ignore on unsupported hosts.
    } on PlatformException catch (error) {
      debugPrint('Speech stop error: $error');
    }
  }

  @override
  Future<void> cancelListening() async {
    _setListening(false);
    _onError = null;
    try {
      await _speech.cancel();
    } on MissingPluginException {
      // Ignore on unsupported hosts.
    } on PlatformException catch (error) {
      debugPrint('Speech cancel error: $error');
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _onListeningChanged = null;
    _onError = null;
    await cancelListening();
  }

  void _handleStatus(String status) {
    if (_disposed) {
      return;
    }
    if (status == SpeechToText.listeningStatus) {
      _setListening(true);
    } else if (status == SpeechToText.notListeningStatus ||
        status == SpeechToText.doneStatus) {
      _setListening(false);
    }
  }

  void _handleError(SpeechRecognitionError error) {
    if (_disposed) {
      return;
    }
    _setListening(false);
    final SpeechFailureReason reason = _mapErrorReason(error.errorMsg);
    _onError?.call(reason, error.errorMsg);
  }

  void _setListening(bool value) {
    if (_listening == value) {
      return;
    }
    _listening = value;
    _onListeningChanged?.call(value);
  }

  static SpeechFailureReason _mapErrorReason(String errorMsg) {
    final String lower = errorMsg.toLowerCase();
    if (lower.contains('permission')) {
      return SpeechFailureReason.permissionDenied;
    }
    if (lower.contains('no_match') || lower.contains('no match')) {
      return SpeechFailureReason.noMatch;
    }
    if (lower.contains('timeout')) {
      return SpeechFailureReason.timeout;
    }
    if (lower.contains('unavailable') || lower.contains('disabled')) {
      return SpeechFailureReason.unavailable;
    }
    return SpeechFailureReason.error;
  }
}

