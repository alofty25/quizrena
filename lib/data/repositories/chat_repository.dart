import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../datasources/remote/chatbot_service.dart';
import '../models/chat_message.dart';

/// Why a request to Qiri failed.
enum ChatFailureReason {
  /// No server, a timeout or no base url: Qiri is asleep.
  unreachable,

  /// The server answered, but not with a usable reply.
  badResponse,
}

sealed class ChatResult {
  const ChatResult();
}

/// The reply so far, while Qiri is still writing.
class ChatPartial extends ChatResult {
  const ChatPartial(this.text);
  final String text;
}

class ChatSuccess extends ChatResult {
  const ChatSuccess(this.reply);
  final String reply;
}

class ChatFailure extends ChatResult {
  const ChatFailure(this.reason);
  final ChatFailureReason reason;
}

/// Builds the prompt for Qiri and never throws: every error comes back
/// as a [ChatFailure].
class ChatRepository {
  ChatRepository({required this._service});

  final ChatbotService _service;

  /// How many recent messages are sent along with the system prompt.
  static const int historyLength = 6;

  static const String systemPrompt = '''
You are Qiri, the friendly support assistant inside the Quizrena trivia app.
Keep answers short (2-4 sentences), warm and simple. Use only the facts below and never make up features.
If the question is not about Quizrena (poems, homework, trivia answers, other apps), politely say you can only help with Quizrena.
If the facts below don't cover it, say you're not sure.

Quizrena facts:
- Game modes: Solo (play alone), Pass & Play (2-4 players share one phone), Challenge a Friend (send the same questions), Custom Pack (play your own questions).
- Each question has a 15 second timer.
- Scoring: 100 points for a correct answer. Time bonus up to +50 for answering fast. Streak bonus +20 per correct answer in a row, up to +100. A wrong answer, timeout or skip gives 0 and resets the streak.
- Lifelines, each usable once per game: 50/50 removes two wrong answers, Skip moves to the next question.
- You can answer by voice with the microphone button, and questions can be read aloud (Auto-read questions in Settings).
- Categories come from the Open Trivia Database. Difficulty can be Any, Easy, Medium or Hard. The Adaptive switch in game setup picks the level from your recent accuracy and speed.
- Offline mode: questions are saved on the phone while you play online. Later, with no internet at all, you can still play using those saved questions. Scores sync when you are back online.
- Daily Challenge: one round per day. Playing every day builds your day streak on the Home screen.
- Question Packs: create your own packs of questions and play them in Custom Pack mode.
- Leaderboards & Profile: see rankings and your stats.
- Account: sign up or log in with email and password. "Forgot password" sends a reset email.
- Settings: theme (System, Light, Dark) and Auto-read questions.''';

  Future<bool> isOnline() async {
    if (!_service.config.isConfigured) {
      return false;
    }
    try {
      await _service.checkHealth();
      return true;
    } on DioException catch (error) {
      debugPrint('Qiri health check failed: ${error.type.name}');
      return false;
    }
  }

  /// Emits a [ChatPartial] as the reply grows, then ends with one
  /// [ChatSuccess] or [ChatFailure].
  Stream<ChatResult> ask(List<ChatMessage> history) async* {
    if (!_service.config.isConfigured) {
      yield const ChatFailure(ChatFailureReason.unreachable);
      return;
    }

    final List<ChatMessage> real = history
        .where((ChatMessage message) => !message.isError)
        .toList();
    final int start = real.length > historyLength
        ? real.length - historyLength
        : 0;
    final List<Map<String, String>> messages = [
      {'role': 'system', 'content': systemPrompt},
      for (final ChatMessage message in real.sublist(start)) message.toJson(),
    ];

    try {
      String reply = '';
      await for (final String piece in _service.streamReply(messages)) {
        reply += piece;
        if (reply.trim().isNotEmpty) {
          yield ChatPartial(reply.trim());
        }
      }
      yield reply.trim().isEmpty
          ? const ChatFailure(ChatFailureReason.badResponse)
          : ChatSuccess(reply.trim());
    } on DioException catch (error) {
      debugPrint('Qiri request failed: ${error.type.name}');
      yield ChatFailure(_reasonFor(error));
    } catch (error) {
      // Missing fields or wrong types in the JSON
      debugPrint('Qiri reply could not be read: $error');
      yield const ChatFailure(ChatFailureReason.badResponse);
    }
  }

  void close() => _service.close();

  static ChatFailureReason _reasonFor(DioException error) {
    switch (error.type) {
      case DioExceptionType.badResponse:
        return ChatFailureReason.badResponse;
      default:
        return ChatFailureReason.unreachable;
    }
  }
}
