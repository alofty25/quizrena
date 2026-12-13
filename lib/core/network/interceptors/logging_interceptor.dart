import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Prints one line per request in debug builds: method, url, status, time.
/// Bodies are left out so chat messages don't end up in the logs.
class LoggingInterceptor extends Interceptor {
  static const String _startKey = 'startedAt';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now();
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _log(response.requestOptions, '${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(
      err.requestOptions,
      err.response?.statusCode?.toString() ?? err.type.name,
    );
    handler.next(err);
  }

  void _log(RequestOptions options, String result) {
    if (!kDebugMode) {
      return;
    }
    final DateTime? start = options.extra[_startKey] as DateTime?;
    final int ms = start == null
        ? 0
        : DateTime.now().difference(start).inMilliseconds;
    debugPrint('[dio] ${options.method} ${options.uri} -> $result (${ms}ms)');
  }
}
