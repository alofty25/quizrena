import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreDataSource {
  FirestoreDataSource(this._firestore);

  final FirebaseFirestore _firestore;
  FirebaseFirestore get firestore => _firestore;
  CollectionReference<Map<String, dynamic>> get profiles =>
      _firestore.collection('profiles');
  CollectionReference<Map<String, dynamic>> get nicknames =>
      _firestore.collection('nicknames');

}

class NicknameTakenException implements Exception {
  const NicknameTakenException();
}

