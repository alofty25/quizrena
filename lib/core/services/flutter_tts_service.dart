import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'tts_service.dart';

/// [TtsService] implementation backed by the `flutter_tts` plugin.
///
/// Configures the engine lazily before the first utterance and uses a
/// monotonic generation counter so a concurrent [stop] or [dispose] cancels any
/// pending [speak] that was still awaiting initialization.
class FlutterTtsService implements TtsService {
  FlutterTtsService({
    FlutterTts? flutterTts,
    this.language = defaultLanguage,
    this.speechRate = defaultSpeechRate,
    this.pitch = defaultPitch,
    this.volume = defaultVolume,
  }) : _flutterTts = flutterTts ?? FlutterTts();

  static const String defaultLanguage = 'en-US';
  static const double defaultSpeechRate = 0.5;
  static const double defaultPitch = 1.0;
  static const double defaultVolume = 1.0;

  final FlutterTts _flutterTts;
  final String language;
  final double speechRate;
  final double pitch;
  final double volume;

  Future<void>? _initFuture;
  int _generation = 0;
  bool _disposed = false;

  @override
  Future<void> speak(String text) async {
    final String trimmed = text.trim();
    if (_disposed || trimmed.isEmpty) {
      return;
    }

    final int speakGeneration = ++_generation;
    await _ensureInitialized();

    // Abort if stop() or dispose() ran while the engine was initializing.
    if (_disposed || speakGeneration != _generation) {
      return;
    }

    await _runSafe(() => _flutterTts.speak(trimmed));
  }

  @override
  Future<void> stop() async {
    _generation++;
    if (_disposed) {
      return;
    }
    await _runSafe(_flutterTts.stop);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _generation++;
    await _runSafe(_flutterTts.stop);
  }

  Future<void> _ensureInitialized() {
    return _initFuture ??= _configure();
  }

  Future<void> _configure() async {
    await _runSafe(() => _flutterTts.awaitSpeakCompletion(false));
    await _runSafe(() => _flutterTts.setLanguage(language));
    await _runSafe(() => _flutterTts.setSpeechRate(speechRate));
    await _runSafe(() => _flutterTts.setVolume(volume));
    await _runSafe(() => _flutterTts.setPitch(pitch));
  }

  Future<void> _runSafe(Future<dynamic> Function() action) async {
    try {
      await action();
    } on MissingPluginException catch (error) {
      debugPrint('TTS unavailable on this platform: $error');
    } on PlatformException catch (error) {
      debugPrint('TTS platform error: $error');
    }
  }
}

