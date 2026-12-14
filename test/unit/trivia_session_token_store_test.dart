import 'package:flutter_test/flutter_test.dart';
import 'package:quizrena/core/constants/storage_keys.dart';
import 'package:quizrena/data/datasources/local/trivia_session_token_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late TriviaSessionTokenStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    store = TriviaSessionTokenStore();
  });

  test('returns null when no token has been saved', () async {
    expect(await store.read(), isNull);
  });

  test('saves and reads the token', () async {
    await store.write('token-one');

    expect(await store.read(), 'token-one');
  });

  test('replaces a previously saved token', () async {
    await store.write('expired-token');
    await store.write('new-token');

    expect(await store.read(), 'new-token');
  });
}
