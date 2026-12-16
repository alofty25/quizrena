import 'dart:async';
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

/// One server-sent event with the next [piece] of a reply.
Uint8List sseEvent(String piece) {
  final String json = jsonEncode({
    'choices': [
      {
        'delta': {'content': piece},
      },
    ],
  });
  return utf8.encode('data: $json\n\n');
}

final Uint8List sseDone = utf8.encode('data: [DONE]\n\n');

ResponseBody sseBody(Stream<Uint8List> events) {
  return ResponseBody(
    events,
    200,
    headers: {
      Headers.contentTypeHeader: ['text/event-stream'],
    },
  );
}

/// A healthy server whose reply is whatever the test adds to [events].
FakeHandler streams(StreamController<Uint8List> events) {
  return (RequestOptions options) async {
    if (options.path == '/health') {
      return jsonBody({'status': 'ok'});
    }
    return sseBody(events.stream);
  };
}

/// A healthy server whose model always replies with [reply].
FakeHandler replies(String reply) {
  return (RequestOptions options) async {
    if (options.path == '/health') {
      return jsonBody({'status': 'ok'});
    }
    return sseBody(Stream.fromIterable([sseEvent(reply), sseDone]));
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
