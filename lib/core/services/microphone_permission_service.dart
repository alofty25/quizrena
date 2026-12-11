import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Current authorization state for the device microphone.
enum MicrophonePermissionState {
  granted,
  denied,
  permanentlyDenied,
}

/// Abstraction over microphone permission checks and requests so UI flows can
/// show an explanation rationale and be unit/widget tested without OS dialogs.
abstract class MicrophonePermissionService {
  /// Checks the current microphone permission status without prompting.
  Future<MicrophonePermissionState> checkStatus();

  /// Requests microphone permission from the OS.
  Future<MicrophonePermissionState> requestPermission();

  /// Opens the app's system settings page when permission is permanently denied.
  Future<bool> openSettings();
}

/// [MicrophonePermissionService] backed by `permission_handler`.
class PermissionHandlerMicrophoneService
    implements MicrophonePermissionService {
  const PermissionHandlerMicrophoneService();

  @override
  Future<MicrophonePermissionState> checkStatus() async {
    try {
      final PermissionStatus status = await Permission.microphone.status;
      return _mapStatus(status);
    } on MissingPluginException catch (error) {
      debugPrint('Microphone permission check unavailable: $error');
      return MicrophonePermissionState.denied;
    } on PlatformException catch (error) {
      debugPrint('Microphone permission check error: $error');
      return MicrophonePermissionState.denied;
    }
  }

  @override
  Future<MicrophonePermissionState> requestPermission() async {
    try {
      final PermissionStatus status = await Permission.microphone.request();
      return _mapStatus(status);
    } on MissingPluginException catch (error) {
      debugPrint('Microphone permission request unavailable: $error');
      return MicrophonePermissionState.denied;
    } on PlatformException catch (error) {
      debugPrint('Microphone permission request error: $error');
      return MicrophonePermissionState.denied;
    }
  }

  @override
  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static MicrophonePermissionState _mapStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited || status.isProvisional) {
      return MicrophonePermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicrophonePermissionState.permanentlyDenied;
    }
    return MicrophonePermissionState.denied;
  }
}

