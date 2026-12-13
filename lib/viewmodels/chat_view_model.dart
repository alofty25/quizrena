import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:quizrena/data/models/chat_message.dart';
import 'package:quizrena/data/repositories/chat_repository.dart';

enum ChatStatus { checking, online, typing, sleeping }

/// Which picture of Qiri the chat shows.
enum QiriPose { idle, thinking, solved, confused, sleeping }

/// State of the Qiri support chat. Messages live here, in memory only.
class ChatViewModel extends ChangeNotifier {
  ChatViewModel({
    required this._repository,
    this.idleTimeout = const Duration(minutes: 2),
    this.reactionTime = const Duration(seconds: 2),
  });

  // Null in tests and previews without the chatbot
  final ChatRepository? _repository;

  /// Qiri dozes off after this long without a question.
  final Duration idleTimeout;

  /// How long the solved / confused face stays before going back to idle.
  final Duration reactionTime;

  static const String name = 'Qiri';

  final List<ChatMessage> _messages = [];
  ChatStatus _status = ChatStatus.checking;
  bool _dozing = false;
  QiriPose? _reaction;
  Timer? _idleTimer;
  Timer? _reactionTimer;
  int _nextId = 0;
  bool _disposed = false;

  List<ChatMessage> get messages => List.unmodifiable(_messages);

  ChatStatus get status => _status;

  /// Asleep because nobody asked anything for a while. Typing wakes her up.
  bool get isDozing => _dozing;

  bool get isSleeping => _status == ChatStatus.sleeping;

  /// The text field is usable. Off only when Qiri is offline.
  bool get canType => _status != ChatStatus.sleeping;

  /// A question can be sent right now (also while dozing).
  bool get canSend => _status == ChatStatus.online;

  QiriPose get pose {
    switch (_status) {
      case ChatStatus.checking:
      case ChatStatus.typing:
        return QiriPose.thinking;
      case ChatStatus.sleeping:
        return QiriPose.sleeping;
      case ChatStatus.online:
        if (_dozing) {
          return QiriPose.sleeping;
        }
        return _reaction ?? QiriPose.idle;
    }
  }

  /// Short line under Qiri's name in the header.
  String get statusText {
    switch (_status) {
      case ChatStatus.checking:
        return 'Waking up...';
      case ChatStatus.typing:
        return 'Typing...';
      case ChatStatus.sleeping:
        return 'Offline';
      case ChatStatus.online:
        return _dozing ? 'Dozing, type to wake her up' : 'Online';
    }
  }

  static const String sleepingText = '$name is sleeping at the moment';

  /// Runs on screen open and on Retry.
  Future<void> checkHealth() async {
    _status = ChatStatus.checking;
    _dozing = false;
    _reaction = null;
    _cancelTimers();
    _notify();

    final ChatRepository? repository = _repository;
    final bool online = repository != null && await repository.isOnline();
    if (_disposed) {
      return;
    }

    _status = online ? ChatStatus.online : ChatStatus.sleeping;
    if (online) {
      _restartIdleTimer();
    }
    _notify();
  }

  /// Called when the user taps the text field.
  void wake() {
    if (_dozing) {
      checkHealth();
    }
  }

  Future<void> send(String text) async {
    final String question = text.trim();
    final ChatRepository? repository = _repository;
    if (question.isEmpty ||
        _status != ChatStatus.online ||
        repository == null) {
      return;
    }

    _dozing = false;
    _reaction = null;
    _cancelTimers();
    _add(ChatRole.user, question);
    _status = ChatStatus.typing;
    _notify();

    final ChatResult result = await repository.ask(messages);
    if (_disposed) {
      return;
    }

    switch (result) {
      case ChatSuccess(:final String reply):
        _add(ChatRole.assistant, reply);
        _status = ChatStatus.online;
        _react(QiriPose.solved);
      case ChatFailure(reason: ChatFailureReason.unreachable):
        _status = ChatStatus.sleeping;
      case ChatFailure(reason: ChatFailureReason.badResponse):
        _add(
          ChatRole.assistant,
          'Hmm, I got a little confused. Could you ask that again?',
          isError: true,
        );
        _status = ChatStatus.online;
        _react(QiriPose.confused);
    }

    if (_status == ChatStatus.online) {
      _restartIdleTimer();
    }
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelTimers();
    super.dispose();
  }

  void _add(ChatRole role, String text, {bool isError = false}) {
    _messages.add(
      ChatMessage(
        id: '${_nextId++}',
        role: role,
        text: text,
        createdAt: DateTime.now(),
        isError: isError,
      ),
    );
  }

  void _react(QiriPose pose) {
    _reaction = pose;
    _reactionTimer = Timer(reactionTime, () {
      _reaction = null;
      _notify();
    });
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(idleTimeout, () {
      if (_status == ChatStatus.online) {
        _dozing = true;
        _notify();
      }
    });
  }

  void _cancelTimers() {
    _idleTimer?.cancel();
    _reactionTimer?.cancel();
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }
}
