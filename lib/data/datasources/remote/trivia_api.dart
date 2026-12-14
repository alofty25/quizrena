import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/errors/trivia_exception.dart';
import '../../models/category_model.dart';
import '../../models/question_model.dart';
import '../local/trivia_session_token_store.dart';

/// Calls the Open Trivia Database (https://opentdb.com).
class TriviaApi {
  TriviaApi({http.Client? client, TriviaSessionTokenStore? tokenStore})
    : _client = client ?? http.Client(),
      _tokenStore = tokenStore ?? TriviaSessionTokenStore();

  static const String host = 'opentdb.com';
  static const Duration timeout = Duration(seconds: 10);

  final http.Client _client;
  final TriviaSessionTokenStore _tokenStore;

  Future<List<Category>> fetchCategories() async {
    final Map<String, dynamic> body = await _get('/api_category.php', {});
    final List<dynamic> items = body['trivia_categories'] as List<dynamic>;
    return items
        .map((dynamic item) => Category.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// [categoryId] null means any category, [difficulty] null any difficulty.
  Future<List<Question>> fetchQuestions({
    required int amount,
    int? categoryId,
    String? difficulty,
  }) async {
    String token = await _sessionToken();
    int retries = 0;
    while (true) {
      final Map<String, dynamic> body = await _get('/api.php', {
        'amount': '$amount',
        'encode': 'base64',
        'token': token,
        if (categoryId != null) 'category': '$categoryId',
        'difficulty': ?difficulty,
      });

      final int code = _responseCode(body);
      if (retries == 0 && code == 3) {
        token = await _requestSessionToken();
        retries++;
        continue;
      }
      if (retries == 0 && code == 4) {
        await _resetSessionToken(token);
        retries++;
        continue;
      }
      if (code != 0) {
        throw TriviaApiException(_describe(code));
      }

      final List<dynamic> results = body['results'] as List<dynamic>;
      return results
          .map(
            (dynamic item) => Question.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    }
  }

  void close() => _client.close();

  Future<String> _sessionToken() async {
    final String? savedToken = await _tokenStore.read();
    if (savedToken != null && savedToken.isNotEmpty) {
      return savedToken;
    }

    return _requestSessionToken();
  }

  Future<String> _requestSessionToken() async {
    final Map<String, dynamic> body = await _get('/api_token.php', {
      'command': 'request',
    });
    final int code = _responseCode(body);
    if (code != 0) {
      throw TriviaApiException(_describe(code));
    }
    final Object? token = body['token'];
    if (token is! String || token.isEmpty) {
      throw const TriviaApiException('Invalid token response');
    }

    await _tokenStore.write(token);
    return token;
  }

  Future<void> _resetSessionToken(String token) async {
    final Map<String, dynamic> body = await _get('/api_token.php', {
      'command': 'reset',
      'token': token,
    });
    final int code = _responseCode(body);
    if (code != 0) {
      throw TriviaApiException(_describe(code));
    }
  }

  int _responseCode(Map<String, dynamic> body) {
    final Object? responseCode = body['response_code'];
    if (responseCode is! num) {
      throw const TriviaApiException('Invalid response');
    }
    return responseCode.toInt();
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> query,
  ) async {
    final Uri uri = Uri.https(host, path, query);
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on Exception catch (error) {
      throw TriviaApiException('Request failed: $error');
    }
    if (response.statusCode != 200) {
      throw TriviaApiException('HTTP ${response.statusCode}');
    }
    try {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw const TriviaApiException('Invalid response');
    }
  }

  // https://opentdb.com/api_config.php
  static String _describe(int code) {
    switch (code) {
      case 1:
        return 'Not enough questions for this choice';
      case 2:
        return 'Invalid parameter';
      case 5:
        return 'Too many requests, try again in a few seconds';
      default:
        return 'Open Trivia DB error $code';
    }
  }
}
