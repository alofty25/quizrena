import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:quizrena/core/config/chatbot_config.dart';
import 'package:quizrena/data/datasources/remote/chatbot_service.dart';
import 'package:quizrena/data/repositories/chat_repository.dart';

typedef FakeHandler = Future<ResponseBody> Function(RequestOptions options);

/// Answers Dio requests without a network, like a mock llama-server.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);

  FakeHandler handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(Object body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

/// A healthy server whose model always replies with [reply].
FakeHandler replies(String reply) {
  return (RequestOptions options) async {
    if (options.path == '/health') {
      return jsonBody({'status': 'ok'});
    }
    return jsonBody({
      'choices': [
        {
          'message': {'role': 'assistant', 'content': reply},
        },
      ],
    });
  };
}

FakeHandler failsWith(DioExceptionType type) {
  return (RequestOptions options) async {
    throw DioException(requestOptions: options, type: type);
  };
}

ChatRepository fakeRepository(
  FakeAdapter adapter, {
  String baseUrl = 'http://qiri.test',
}) {
  final Dio dio = Dio(BaseOptions(baseUrl: baseUrl))
    ..httpClientAdapter = adapter;
  return ChatRepository(
    service: ChatbotService(
      config: ChatbotConfig(baseUrl: baseUrl),
      dio: dio,
    ),
  );
}
