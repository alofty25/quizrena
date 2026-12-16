import 'package:cloud_firestore/cloud_firestore.dart';

class LeaderboardRepository {
  LeaderboardRepository(this._firestore);

  static const int _limit = 20;

  final FirebaseFirestore _firestore;

  Future<List<Map<String, String>>> getGlobalEntries(String? uid) {
    return _loadEntries('global_scores', uid);
  }

  Future<List<Map<String, String>>> getWeeklyEntries(
    String? uid, {
    required String weekKey,
  }) {
    return _loadEntries('weekly_scores', uid, weekKey: weekKey);
  }

  Future<List<Map<String, String>>> _loadEntries(
    String collectionName,
    String? uid, {
    String? weekKey,
  }) async {
    final CollectionReference<Map<String, dynamic>> collection = _firestore
        .collection(collectionName);
    final Query<Map<String, dynamic>> query = weekKey == null
        ? collection
        : collection.where('weekKey', isEqualTo: weekKey);
    final QuerySnapshot<Map<String, dynamic>> top = await query
        .orderBy('score', descending: true)
        .limit(_limit)
        .get();
    final List<Map<String, String>> entries = _rankEntries(top.docs);

    if (uid == null || entries.any((entry) => entry['uid'] == uid)) {
      return entries;
    }

    final String playerId = weekKey == null ? uid : '${weekKey}_$uid';
    final Map<String, dynamic>? player = (await collection.doc(playerId).get())
        .data();
    if (player == null) {
      return entries;
    }

    final int score = (player['score'] as num?)?.toInt() ?? 0;
    final AggregateQuerySnapshot higherScores = await query
        .where('score', isGreaterThan: score)
        .orderBy('score', descending: true)
        .count()
        .get();
    entries.add(<String, String>{
      'uid': uid,
      'nickname': player['nickname'] as String? ?? 'Player',
      'score': '$score',
      'rank': '${(higherScores.count ?? 0) + 1}',
    });
    return entries;
  }

  List<Map<String, String>> _rankEntries(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    final List<Map<String, String>> entries = [];
    int? previousScore;
    int rank = 0;
    for (int index = 0; index < documents.length; index++) {
      final Map<String, dynamic> data = documents[index].data();
      final int score = (data['score'] as num?)?.toInt() ?? 0;
      if (score != previousScore) {
        rank = index + 1;
      }
      entries.add(<String, String>{
        'uid': data['uid'] as String,
        'nickname': data['nickname'] as String? ?? 'Player',
        'score': '$score',
        'rank': '$rank',
      });
      previousScore = score;
    }
    return entries;
  }
}
