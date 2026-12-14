import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/storage_keys.dart';

/// Persists the Open Trivia DB session token between app launches.
class TriviaSessionTokenStore {
  Future<String?> read() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    return preferences.getString(StorageKeys.triviaSessionToken);
  }

  Future<void> write(String token) async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(StorageKeys.triviaSessionToken, token);
  }
}
