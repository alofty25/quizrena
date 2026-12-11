import 'package:flutter/foundation.dart';

/// Recognized speech output emitted by [SpeechRecognitionService].
@immutable
class SpeechTranscript {
  const SpeechTranscript({
    required this.words,
    required this.isFinal,
    this.alternates = const <String>[],
  });

  /// Primary recognized phrase.
  final String words;

  /// Whether recognition for this utterance has completed.
  final bool isFinal;

  /// Additional ranked hypotheses returned by the recognizer, if any.
  final List<String> alternates;
}

/// High-level reason a speech recognition attempt failed without producing an
/// answer.
enum SpeechFailureReason {
  unavailable,
  permissionDenied,
  noMatch,
  timeout,
  error,
}

/// Abstraction over platform speech-to-text so callers stay decoupled from
/// plugins and can be mocked or faked in unit and widget tests.
abstract class SpeechRecognitionService {
  /// Whether the recognizer is currently listening to the microphone.
  bool get isListening;

  /// Initializes the underlying speech recognizer.
  ///
  /// Returns `false` if speech recognition is unavailable or permission was
  /// denied.
  Future<bool> initialize();

  /// Starts listening for a spoken phrase.
  ///
  /// Returns `true` if listening started successfully.
  Future<bool> startListening({
    required void Function(SpeechTranscript transcript) onResult,
    void Function(bool isListening)? onListeningChanged,
    void Function(SpeechFailureReason reason, String message)? onError,
    Duration listenFor = const Duration(seconds: 8),
    Duration pauseFor = const Duration(seconds: 3),
  });

  /// Stops listening gracefully, allowing a final recognition result to flush.
  Future<void> stopListening();

  /// Cancels listening immediately without waiting for final results.
  Future<void> cancelListening();

  /// Releases resources associated with the speech service.
  Future<void> dispose();
}

