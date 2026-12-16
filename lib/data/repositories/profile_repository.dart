import 'package:quizrena/data/datasources/firebase/profile_remote_data_source.dart';
import 'package:quizrena/data/datasources/local/app_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileRepository {
  ProfileRepository({
    required AppDatabase database,
    required FirestoreDataSource remote,
  }) : _database = database,
       _remote = remote;

  final AppDatabase _database;
  final FirestoreDataSource _remote;

  Future<void> createProfile({
    required String uid, 
    required String nickname
  }) async {
    final cleanNickName = (nickname.trim()).toLowerCase();

    final nicknameRef = _remote.nicknames.doc(cleanNickName);
    final profileRef = _remote.profiles.doc(uid);

    await _remote.firestore.runTransaction<void>((transaction) async {
      final reservation = await transaction.get(nicknameRef);

      // check nickname uniqness
      if (reservation.exists) {
        throw NicknameTakenException();
      }

      // write in bot docs in one transaction to handle concurrency
      transaction.set(nicknameRef, <String, Object?>{
        'uid': uid,
        'nickname': cleanNickName,
      });

      transaction.set(profileRef, <String, Object?>{
        'uid': uid,
        'nickname': cleanNickName,
        'createdAt': FieldValue.serverTimestamp(),
        'statsSummary': <String, int>{
          'gamesPlayed': 0,
          'wins': 0,
          'bestScore': 0,
        },
      });
    });

    await _cachePlayerLocally(uid: uid, nickname: cleanNickName);
  }

  Future<void> _cachePlayerLocally({
    required String uid,
    required String nickname,
  }) async {
    final existingPlayer = await _database.players.findById(uid);

    if (existingPlayer == null) {
      await _database.players.insert(<String, Object?>{
        'id': uid,
        'nickname': nickname,
        'is_guest': 0,
        'is_remote': 0,
        'joined_at': DateTime.now().millisecondsSinceEpoch,
      });

      return;
    }

    await _database.players.update(uid, <String, Object?>{
      'nickname': nickname,
      'is_guest': 0,
      'is_remote': 0,
    });
  }
}


class NicknameTakenException implements Exception {
  const NicknameTakenException();
}