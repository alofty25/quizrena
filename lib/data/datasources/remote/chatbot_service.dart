import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/config/chatbot_config.dart';
import '../../../core/network/interceptors/logging_interceptor.dart';

/// Talks to the llama-server that runs Qiri on the dev laptop.
/// Throws [DioException] on any failure, the repository turns it into a result.
class ChatbotService {
  ChatbotService({required this.config, Dio? dio})
    : _dio = dio ?? _createDio(config);

  final ChatbotConfig config;
  final Dio _dio;

  static Dio _createDio(ChatbotConfig config) {
    final Dio dio = Dio(
      BaseOptions(
        baseUrl: config.baseUrl,
        connectTimeout: const Duration(seconds: 3),
        receiveTimeout: const Duration(seconds: 60),
        contentType: Headers.jsonContentType,
      ),
    );
    dio.interceptors.add(LoggingInterceptor());
    return dio;
  }

  /// Completes when the model is loaded and ready.
  Future<void> checkHealth() async {
    await _dio.get<dynamic>('/health');
  }

  /// Sends the conversation and emits the reply piece by piece.
  Stream<String> streamReply(List<Map<String, String>> messages) async* {
    final CancelToken cancelToken = CancelToken();
    try {
      final Response<ResponseBody> response = await _dio.post<ResponseBody>(
        '/v1/chat/completions',
        data: {
          'model': config.model,
          'messages': messages,
          'stream': true,
          'temperature': 0.6,
          'max_tokens': 400,
          // Qwen thinks out loud by default, not wanted in a chat bubble
          'chat_template_kwargs': {'enable_thinking': false},
        },
        options: Options(responseType: ResponseType.stream),
        cancelToken: cancelToken,
      );

      final Stream<String> lines = response.data!.stream
          .handleError(
            // The connection dropped in the middle of a reply
            (Object error) => throw DioException.connectionError(
              requestOptions: response.requestOptions,
              reason: '$error',
              error: error,
            ),
            test: (Object? error) => error is! DioException,
          )
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      // Server-sent events: one "data: {json}" line per piece
      await for (final String line in lines) {
        if (!line.startsWith('data:')) {
          continue;
        }
        final String data = line.substring('data:'.length).trim();
        if (data == '[DONE]') {
          return;
        }
        final String piece = _pieceOf(data);
        if (piece.isNotEmpty) {
          yield piece;
        }
      }
    } finally {
      // Stops the model when the listener leaves before the reply is done
      cancelToken.cancel();
    }
  }

  static String _pieceOf(String data) {
    final Map<String, dynamic> json = jsonDecode(data) as Map<String, dynamic>;
    final List<dynamic> choices = json['choices'] as List<dynamic>;
    if (choices.isEmpty) {
      return '';
    }
    final Map<String, dynamic> delta =
        (choices.first as Map<String, dynamic>)['delta']
            as Map<String, dynamic>;
    return delta['content'] as String? ?? '';
  }

  void close() => _dio.close(force: true);
}
