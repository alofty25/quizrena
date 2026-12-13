import 'package:flutter/material.dart';

/// Dialogs explaining why microphone permission is needed before prompting the
/// OS or guiding the player to system settings when permanently denied.
class MicrophonePermissionDialog {
  MicrophonePermissionDialog._();

  /// Shows a clear explanation for why Quizrena needs microphone access.
  ///
  /// Returns `true` if the player chooses to continue to the OS permission prompt.
  static Future<bool> showRationale(BuildContext context) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.mic_rounded),
          title: const Text('Allow microphone access'),
          content: const Text(
            'Quizrena uses your microphone so you can answer questions by '
            'saying "A", "option B", or the answer text. Audio is only used '
            'while listening for your answer.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  /// Shows a prompt directing the player to app settings when microphone
  /// permission has been permanently denied.
  ///
  /// Returns `true` if the player taps `Open settings`.
  static Future<bool> showSettingsPrompt(BuildContext context) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          icon: const Icon(Icons.mic_off_rounded),
          title: const Text('Microphone access is off'),
          content: const Text(
            'Microphone permission was previously denied. Enable it in app '
            'settings to answer questions by voice.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Open settings'),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }
}
