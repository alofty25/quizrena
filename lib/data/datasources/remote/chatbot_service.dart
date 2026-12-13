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

  /// Sends the conversation and returns the assistant's reply text.
  Future<String> complete(List<Map<String, String>> messages) async {
    final Response<Map<String, dynamic>> response = await _dio
        .post<Map<String, dynamic>>(
          '/v1/chat/completions',
          data: {
            'model': config.model,
            'messages': messages,
            'stream': false,
            'temperature': 0.6,
            'max_tokens': 400,
            // Qwen thinks out loud by default, not wanted in a chat bubble
            'chat_template_kwargs': {'enable_thinking': false},
          },
        );

    final List<dynamic> choices = response.data!['choices'] as List<dynamic>;
    final Map<String, dynamic> message =
        (choices.first as Map<String, dynamic>)['message']
            as Map<String, dynamic>;
    return (message['content'] as String).trim();
  }

  void close() => _dio.close(force: true);
}
