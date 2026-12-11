import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:permission_handler_platform_interface/permission_handler_platform_interface.dart';
import 'package:quizrena/core/services/microphone_permission_service.dart';
import 'package:quizrena/core/services/speech_recognition_service.dart';
import 'package:quizrena/core/services/speech_to_text_service.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
// ignore: depend_on_referenced_packages
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

class _FakeSpeechToTextPlatform extends SpeechToTextPlatform {
  bool initResult = true;
  bool listenResult = true;
  bool hasPermResult = true;
  int initializeCalls = 0;
  int listenCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;

  @override
  Future<bool> hasPermission() async => hasPermResult;

  @override
  Future<bool> initialize({
    debugLogging = false,
    List<SpeechConfigOption>? options,
  }) async {
    initializeCalls++;
    return initResult;
  }

  @override
  Future<bool> listen({
    String? localeId,
    partialResults = true,
    onDevice = false,
    int listenMode = 0,
    sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    listenCalls++;
    return listenResult;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<List<dynamic>> locales() async => <dynamic>[];

  void emitRecognition(String jsonPayload) {
    onTextRecognition?.call(jsonPayload);
  }

  void emitStatus(String status) {
    onStatus?.call(status);
  }

  void emitError(String jsonError) {
    onError?.call(jsonError);
  }
}

class _FakePermissionHandlerPlatform extends PermissionHandlerPlatform {
  PermissionStatus statusToReturn = PermissionStatus.denied;
  PermissionStatus requestResult = PermissionStatus.granted;
  bool openSettingsResult = true;
  bool throwMissingPlugin = false;

  @override
  Future<PermissionStatus> checkPermissionStatus(Permission permission) async {
    if (throwMissingPlugin) {
      throw MissingPluginException('missing');
    }
    return statusToReturn;
  }

  @override
  Future<Map<Permission, PermissionStatus>> requestPermissions(
    List<Permission> permissions,
  ) async {
    if (throwMissingPlugin) {
      throw MissingPluginException('missing');
    }
    return <Permission, PermissionStatus>{
      for (final Permission p in permissions) p: requestResult,
    };
  }

  @override
  Future<bool> openAppSettings() async {
    if (throwMissingPlugin) {
      throw MissingPluginException('missing');
    }
    return openSettingsResult;
  }

  @override
  Future<ServiceStatus> checkServiceStatus(Permission permission) async =>
      ServiceStatus.enabled;

  @override
  Future<bool> shouldShowRequestPermissionRationale(
    Permission permission,
  ) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SpeechToTextService', () {
    late _FakeSpeechToTextPlatform fakePlatform;
    late SpeechToTextPlatform originalPlatform;

    setUp(() {
      originalPlatform = SpeechToTextPlatform.instance;
      fakePlatform = _FakeSpeechToTextPlatform();
      SpeechToTextPlatform.instance = fakePlatform;
    });

    tearDown(() {
      SpeechToTextPlatform.instance = originalPlatform;
    });

    test('forwards transcripts, alternates, status, and errors', () async {
      final SpeechToText stt = SpeechToText.withMethodChannel();
      final SpeechToTextService service = SpeechToTextService(
        speechToText: stt,
      );

      final List<SpeechTranscript> transcripts = <SpeechTranscript>[];
      final List<bool> listeningStates = <bool>[];
      final List<SpeechFailureReason> errors = <SpeechFailureReason>[];

      final bool started = await service.startListening(
        onResult: transcripts.add,
        onListeningChanged: listeningStates.add,
        onError: (SpeechFailureReason reason, _) => errors.add(reason),
      );

      expect(started, isTrue);
      expect(fakePlatform.initializeCalls, 1);
      expect(fakePlatform.listenCalls, 1);
      expect(listeningStates, contains(true));

      fakePlatform.emitRecognition(
        '{"alternates":[{"recognizedWords":"option B","confidence":0.9},'
        '{"recognizedWords":"option bee","confidence":0.6}],'
        '"resultType":${ResultType.finalResult.value}}',
      );

      expect(transcripts, hasLength(1));
      expect(transcripts.single.words, 'option B');
      expect(transcripts.single.isFinal, isTrue);
      expect(transcripts.single.alternates, <String>['option B', 'option bee']);

      fakePlatform.emitStatus(SpeechToText.doneStatus);
      fakePlatform.emitError('{"errorMsg":"error_no_match","permanent":true}');
      expect(errors, contains(SpeechFailureReason.noMatch));

      await service.stopListening();
      await service.cancelListening();
      await service.dispose();
    });

    test('reports unavailable when initialize returns false', () async {
      fakePlatform.initResult = false;
      final SpeechToText stt = SpeechToText.withMethodChannel();
      final SpeechToTextService service = SpeechToTextService(
        speechToText: stt,
      );

      SpeechFailureReason? errorReason;
      final bool started = await service.startListening(
        onResult: (_) {},
        onError: (SpeechFailureReason reason, _) => errorReason = reason,
      );

      expect(started, isFalse);
      expect(errorReason, SpeechFailureReason.unavailable);
    });
  });

  group('PermissionHandlerMicrophoneService', () {
    late _FakePermissionHandlerPlatform fakePermissions;
    late PermissionHandlerPlatform originalPermissions;

    setUp(() {
      originalPermissions = PermissionHandlerPlatform.instance;
      fakePermissions = _FakePermissionHandlerPlatform();
      PermissionHandlerPlatform.instance = fakePermissions;
    });

    tearDown(() {
      PermissionHandlerPlatform.instance = originalPermissions;
    });

    test('maps granted, denied, permanentlyDenied, and openSettings', () async {
      const PermissionHandlerMicrophoneService service =
          PermissionHandlerMicrophoneService();

      fakePermissions.statusToReturn = PermissionStatus.denied;
      expect(await service.checkStatus(), MicrophonePermissionState.denied);

      fakePermissions.requestResult = PermissionStatus.granted;
      expect(
        await service.requestPermission(),
        MicrophonePermissionState.granted,
      );

      fakePermissions.statusToReturn = PermissionStatus.permanentlyDenied;
      expect(
        await service.checkStatus(),
        MicrophonePermissionState.permanentlyDenied,
      );

      expect(await service.openSettings(), isTrue);
    });

    test('handles MissingPluginException gracefully', () async {
      fakePermissions.throwMissingPlugin = true;
      const PermissionHandlerMicrophoneService service =
          PermissionHandlerMicrophoneService();

      expect(await service.checkStatus(), MicrophonePermissionState.denied);
      expect(
        await service.requestPermission(),
        MicrophonePermissionState.denied,
      );
      expect(await service.openSettings(), isFalse);
    });
  });
}
