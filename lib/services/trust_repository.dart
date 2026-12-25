import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fix.dart';
import '../models/trip.dart';
import 'write_util.dart';

/// "This is right", "this is wrong", and corrections.
class TrustRepository {
  TrustRepository._();
  static final TrustRepository instance = TrustRepository._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _trip(String id) =>
      _db.collection('trips').doc(id);

  /// What this person said about a route: true, false or null.
  Stream<bool?> watchMine(String tripId, String uid) => _trip(tripId)
      .collection('confirms')
      .doc(uid)
      .snapshots()
      .map(
        (DocumentSnapshot<Map<String, dynamic>> d) => d.data()?['ok'] as bool?,
      );

  /// Records one person's word and moves the counts on the route with it.
  /// firestore.rules checks that the two always agree.
  Future<bool> say(
    String tripId,
    String uid, {
    required bool? before,
    required bool ok,
  }) {
    final WriteBatch b = _db.batch();
    b.set(_trip(tripId).collection('confirms').doc(uid), <String, dynamic>{
      'uid': uid,
      'ok': ok,
      'at': FieldValue.serverTimestamp(),
      'v': 1,
    });
    final int right = (ok ? 1 : 0) - (before == true ? 1 : 0);
    final int wrong = (ok ? 0 : 1) - (before == false ? 1 : 0);
    b.update(_trip(tripId), <String, dynamic>{
      if (right != 0) 'okCount': FieldValue.increment(right),
      if (wrong != 0) 'wrongCount': FieldValue.increment(wrong),
      if (ok) 'lastOkAt': FieldValue.serverTimestamp(),
      if (right == 0 && wrong == 0 && !ok)
        'wrongCount': FieldValue.increment(0),
    });
    return commitWrite(b.commit());
  }

  Future<bool> suggest(Trip trip, String uid, FixKind kind, String text) =>
      commitWrite(
        _trip(trip.id).collection('fixes').doc(uid).set(<String, dynamic>{
          'uid': uid,
          'kind': kind.name,
          'text': text.trim(),
          'route': '${trip.fromPlace} → ${trip.toPlace}',
          'status': 'open',
          'at': FieldValue.serverTimestamp(),
          'v': 1,
        }),
      );

  /// Open corrections on one route, for the person who added it.
  Stream<List<Fix>> watchFor(String tripId) => _trip(tripId)
      .collection('fixes')
      .where('status', isEqualTo: 'open')
      .limit(20)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(Fix.fromDoc).toList(),
      );

  /// Open corrections everywhere, for admins.
  Stream<List<Fix>> watchOpen() => _db
      .collectionGroup('fixes')
      .where('status', isEqualTo: 'open')
      .limit(50)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(Fix.fromDoc).toList(),
      );

  Future<bool> settle(Fix f) => commitWrite(
    _trip(f.tripId)
        .collection('fixes')
        .doc(f.uid)
        .update(<String, dynamic>{'status': 'done'}),
  );

  /// Routes added, timings confirmed and corrections sent by one person.
  Future<({int routes, int confirms, int fixes})> countFor(String uid) async {
    Future<int> n(Query<Map<String, dynamic>> q) async =>
        (await q.count().get()).count ?? 0;
    final List<int> c = await Future.wait(<Future<int>>[
      n(_db.collection('trips').where('driverId', isEqualTo: uid)),
      n(_db.collectionGroup('confirms').where('uid', isEqualTo: uid)),
      n(_db.collectionGroup('fixes').where('uid', isEqualTo: uid)),
    ]);
    return (routes: c[0], confirms: c[1], fixes: c[2]);
  }
}
