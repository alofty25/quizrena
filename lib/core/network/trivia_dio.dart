import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/trivia_api_config.dart';
import 'interceptors/logging_interceptor.dart';

Dio createTriviaDio(TriviaApiConfig config) {
  final Dio dio = Dio(
    BaseOptions(
      baseUrl: config.baseUrl,
      connectTimeout: config.connectTimeout,
      receiveTimeout: config.receiveTimeout,
      headers: config.defaultHeaders,
    ),
  );

  if (kDebugMode) {
    dio.interceptors.add(LoggingInterceptor());
  }

  return dio;
}