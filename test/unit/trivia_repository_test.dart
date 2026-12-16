import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quizrena/core/errors/trivia_exception.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:quizrena/data/datasources/local/trivia_session_token_store.dart';
import 'package:quizrena/data/datasources/remote/trivia_api.dart';
import 'package:quizrena/data/models/question_model.dart';
import 'package:quizrena/data/repositories/trivia_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String b64(String text) => base64.encode(utf8.encode(text));

Map<String, Object?> apiQuestion(
  String text, {
  String category = 'General Knowledge',
  String difficulty = 'easy',
}) {
  return {
    'type': b64('multiple'),
    'difficulty': b64(difficulty),
    'category': b64(category),
    'question': b64(text),
    'correct_answer': b64('Right'),
    'incorrect_answers': [b64('Wrong 1'), b64('Wrong 2'), b64('Wrong 3')],
  };
}

const List<Map<String, Object?>> apiCategories = [
  {'id': 9, 'name': 'General Knowledge'},
  {'id': 17, 'name': 'Science & Nature'},
];

/// Fake Open Trivia DB: answers until [online] is set to false.
class FakeServer {
  static const String sessionToken = 'test-session-token';

  bool online = true;
  int responseCode = 0;
  int tokenRequests = 0;
  int resetRequests = 0;
  final List<int> questionResponseCodes = [];
  final List<String> issuedTokens = [];
  final List<String?> resetTokens = [];
  List<Map<String, Object?>> questions = [];
  final List<Uri> requests = [];

  late final MockClient client = MockClient((http.Request request) async {
    requests.add(request.url);
    if (!online) {
      throw http.ClientException('No internet');
    }
    if (request.url.path == '/api_category.php') {
      return http.Response(
        jsonEncode({'trivia_categories': apiCategories}),
        200,
      );
    }
    if (request.url.path == '/api_token.php') {
      if (request.url.queryParameters['command'] == 'reset') {
        resetRequests++;
        resetTokens.add(request.url.queryParameters['token']);
        return http.Response(jsonEncode({'response_code': 0}), 200);
      }
      tokenRequests++;
      final String token = tokenRequests == 1
          ? sessionToken
          : 'replacement-session-token';
      issuedTokens.add(token);
      return http.Response(
        jsonEncode({'response_code': 0, 'token': token}),
        200,
      );
    }
    final int code = questionResponseCodes.isEmpty
        ? responseCode
        : questionResponseCodes.removeAt(0);
    return http.Response(
      jsonEncode({'response_code': code, 'results': questions}),
      200,
    );
  });
}

void main() {
  late AppDatabase database;
  late FakeServer server;
  late TriviaRepository repository;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    server = FakeServer();
    repository = TriviaRepository(
      database: database,
      api: TriviaApi(
        client: server.client,
        tokenStore: TriviaSessionTokenStore(),
      ),
      clock: () => DateTime(2026, 12, 11),
    );
  });

  tearDown(() => database.close());

  /// Downloads [count] General Knowledge questions while online.
  Future<void> cacheQuestions(int count, {String difficulty = 'easy'}) async {
    await repository.getCategories();
    server.questions = [
      for (int i = 0; i < count; i++)
        apiQuestion('$difficulty $i', difficulty: difficulty),
    ];
    await repository.getQuestions(amount: count, categoryId: 9);
  }

  Set<String> texts(List<Question> questions) =>
      questions.map((Question q) => q.question).toSet();

  group('categories', () {
    test('online categories are saved in the cache', () async {
      final categories = await repository.getCategories();

      expect(categories.map((c) => c.name), contains('General Knowledge'));
      expect(await database.categories.findAll(), hasLength(2));
      expect(repository.isOffline, isFalse);
    });

    test('offline categories come from the cache', () async {
      await repository.getCategories();
      server.online = false;

      final categories = await repository.getCategories();

      expect(categories.map((c) => c.id), containsAll([9, 17]));
      expect(repository.isOffline, isTrue);
    });

    test('offline with an empty cache throws NoCategoriesException', () {
      server.online = false;

      expect(repository.getCategories(), throwsA(isA<NoCategoriesException>()));
    });
  });

  group('questions online', () {
    test('API questions are returned and cached', () async {
      await cacheQuestions(3);

      expect(await database.cachedQuestions.countAll(9), 3);
      expect(await database.cachedQuestions.countUnused(9), 3);
      expect(server.requests.last.queryParameters['category'], '9');
      expect(server.requests.last.queryParameters['encode'], 'base64');
      expect(
        server.requests.last.queryParameters['token'],
        FakeServer.sessionToken,
      );
      expect(server.tokenRequests, 1);
      expect(
        server.requests
            .singleWhere((Uri request) => request.path == '/api_token.php')
            .queryParameters['command'],
        'request',
      );
    });

    test('reuses the saved token in a new API client', () async {
      await cacheQuestions(1);
      server.questions = [apiQuestion('next question')];
      final TriviaApi restartedApi = TriviaApi(
        client: server.client,
        tokenStore: TriviaSessionTokenStore(),
      );

      await restartedApi.fetchQuestions(amount: 1, categoryId: 9);

      final List<Uri> questionRequests = server.requests
          .where((Uri request) => request.path == '/api.php')
          .toList();
      expect(server.tokenRequests, 1);
      expect(
        questionRequests.map((Uri request) => request.queryParameters['token']),
        everyElement(FakeServer.sessionToken),
      );
    });

    test(
      'requests a fresh token and retries once for response code 3',
      () async {
        await cacheQuestions(2);
        server.questions = [apiQuestion('recovered', difficulty: 'hard')];
        server.questionResponseCodes.addAll([3, 0]);

        final List<Question> questions = await repository.getQuestions(
          amount: 1,
          categoryId: 9,
          difficulty: 'hard',
        );

        expect(questions, hasLength(1));
        expect(repository.isOffline, isFalse);
        expect(server.tokenRequests, 2);
        final List<Uri> questionRequests = server.requests
            .where((Uri request) => request.path == '/api.php')
            .toList();
        expect(questionRequests, hasLength(3));
        final List<Uri> retryRequests = questionRequests.skip(1).toList();
        expect(
          retryRequests.map((Uri request) => request.queryParameters['token']),
          orderedEquals([server.issuedTokens.first, server.issuedTokens.last]),
        );
        expect(
          retryRequests.map((Uri request) => request.queryParameters['amount']),
          everyElement('1'),
        );
        expect(
          retryRequests.map(
            (Uri request) => request.queryParameters['category'],
          ),
          everyElement('9'),
        );
        expect(
          retryRequests.map(
            (Uri request) => request.queryParameters['difficulty'],
          ),
          everyElement('hard'),
        );
      },
    );

    test('resets the token and retries once for response code 4', () async {
      await cacheQuestions(2);
      server.questions = [apiQuestion('recovered')];
      server.questionResponseCodes.addAll([4, 0]);

      final List<Question> questions = await repository.getQuestions(
        amount: 1,
        categoryId: 9,
      );

      expect(questions, hasLength(1));
      expect(repository.isOffline, isFalse);
      expect(server.tokenRequests, 1);
      expect(server.resetRequests, 1);
      expect(server.resetTokens, [FakeServer.sessionToken]);
      final List<Uri> questionRequests = server.requests
          .where((Uri request) => request.path == '/api.php')
          .toList();
      expect(questionRequests, hasLength(3));
      expect(
        questionRequests
            .skip(1)
            .map((Uri request) => request.queryParameters['token']),
        everyElement(FakeServer.sessionToken),
      );
    });

    test(
      'does not retry again when the retried request still returns code 4',
      () async {
        await cacheQuestions(2);
        server.questionResponseCodes.addAll([4, 4, 0]);

        final List<Question> questions = await repository.getQuestions(
          amount: 1,
          categoryId: 9,
        );

        expect(questions, hasLength(1));
        expect(repository.isOffline, isTrue);
        expect(server.resetRequests, 1);
        expect(
          server.requests.where((Uri request) => request.path == '/api.php'),
          hasLength(3),
        );
      },
    );

    test('any-category questions are cached under their category id', () async {
      await repository.getCategories();
      server.questions = [
        apiQuestion('Q1'),
        apiQuestion('Q2', category: 'Science & Nature'),
        apiQuestion('Q3', category: 'Not a cached category'),
      ];

      final questions = await repository.getQuestions(amount: 3);

      expect(questions, hasLength(3));
      expect(await database.cachedQuestions.countAll(9), 1);
      expect(await database.cachedQuestions.countAll(17), 1);
    });

    test('an API error code falls back to the cache', () async {
      await cacheQuestions(4);
      server.responseCode = 5;

      final questions = await repository.getQuestions(amount: 2, categoryId: 9);

      expect(questions, hasLength(2));
      expect(repository.isOffline, isTrue);
    });
  });

  group('questions offline', () {
    test('a game starts from cached questions', () async {
      await cacheQuestions(5);
      server.online = false;

      final questions = await repository.getQuestions(amount: 5, categoryId: 9);

      expect(questions, hasLength(5));
      final Question first = questions.first;
      expect(first.category, 'General Knowledge');
      expect(first.options, hasLength(4));
      expect(first.options, contains('Right'));
      expect(first.correctOptionIndex, isNot(-1));
    });

    test('no repeats until the category is used up, then it resets', () async {
      await cacheQuestions(6);
      server.online = false;

      final Set<String> seen = {};
      for (int game = 0; game < 3; game++) {
        final questions = await repository.getQuestions(
          amount: 2,
          categoryId: 9,
        );
        expect(seen.intersection(texts(questions)), isEmpty);
        seen.addAll(texts(questions));
      }
      expect(seen, hasLength(6));
      expect(await database.cachedQuestions.countUnused(9), 0);

      // Every question was played: a new rotation starts
      final next = await repository.getQuestions(amount: 2, categoryId: 9);
      expect(next, hasLength(2));
      expect(await database.cachedQuestions.countUnused(9), 4);
    });

    test('the last unused questions come first in the new rotation', () async {
      await cacheQuestions(5);
      server.online = false;

      final Set<String> seen = {};
      for (int game = 0; game < 2; game++) {
        seen.addAll(
          texts(await repository.getQuestions(amount: 2, categoryId: 9)),
        );
      }
      final String last =
          (await database.cachedQuestions.findUnused(9)).single['question']!
              as String;

      final questions = await repository.getQuestions(amount: 2, categoryId: 9);

      expect(texts(questions), hasLength(2));
      expect(texts(questions), contains(last));
      // Both are used in the new rotation, the other three are not
      expect(await database.cachedQuestions.countUnused(9), 3);
    });

    test(
      'too few cached questions throws NotEnoughQuestionsException',
      () async {
        await cacheQuestions(3);
        server.online = false;

        expect(
          repository.getQuestions(amount: 10, categoryId: 9),
          throwsA(
            isA<NotEnoughQuestionsException>()
                .having((e) => e.available, 'available', 3)
                .having((e) => e.needed, 'needed', 10),
          ),
        );
      },
    );

    test('an empty category has a clear message', () async {
      await repository.getCategories();
      server.online = false;

      try {
        await repository.getQuestions(amount: 5, categoryId: 17);
        fail('Expected NotEnoughQuestionsException');
      } on NotEnoughQuestionsException catch (error) {
        expect(error.available, 0);
        expect(error.message, contains('No saved questions'));
      }
    });

    test('difficulty is respected offline', () async {
      await cacheQuestions(3);
      server.online = true;
      server.questions = [
        for (int i = 0; i < 3; i++) apiQuestion('hard $i', difficulty: 'hard'),
      ];
      await repository.getQuestions(amount: 3, categoryId: 9);
      server.online = false;

      final questions = await repository.getQuestions(
        amount: 3,
        categoryId: 9,
        difficulty: 'hard',
      );

      expect(questions.every((q) => q.difficulty == 'hard'), isTrue);
      // The easy rotation is untouched
      expect(
        await database.cachedQuestions.countUnused(9, difficulty: 'easy'),
        3,
      );
    });
  });
}
