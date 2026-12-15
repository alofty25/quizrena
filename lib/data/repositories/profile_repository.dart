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

  Future<void> createProfile({required uid, required nickname}) async {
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
        'nickname' : cleanNickName,
        'createdAt': FieldValue.serverTimestamp(),
        'statsSummary': <String, int>{
          'gamesPlayed': 0,
          'wins': 0,
          'bestScore': 0,
        },
      });
    });
  }
}
