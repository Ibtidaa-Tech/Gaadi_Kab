import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/activity.dart';
import 'write_util.dart';

/// Traveller reports, "I'll join" and fares for one trip (round 3).
///
/// Cost: the trip details screen listens to today's reports and joins, and
/// the latest [fareLimit] fares - reads grow with activity on that one trip,
/// and nothing is read from search results.
class ActivityRepository {
  ActivityRepository._();
  static final ActivityRepository instance = ActivityRepository._();

  static const int schemaVersion = 1;
  static const int dayLimit = 100;
  static const int fareLimit = 30;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _sub(String tripId, String name) =>
      _db.collection('trips').doc(tripId).collection(name);

  static String dailyId(String uid, String date) => '${uid}_$date';

  // ---- reports ----
  Stream<List<PassengerReport>> watchReports(String tripId, String date) =>
      _sub(tripId, 'reports')
          .where('date', isEqualTo: date)
          .limit(dayLimit)
          .snapshots()
          .map(
            (snap) =>
                [for (final d in snap.docs) PassengerReport.fromMap(d.data())]
                    .whereType<PassengerReport>()
                    .toList(),
          );

  Future<bool> setReport(String tripId, PassengerReport r) => commitWrite(
    _sub(tripId, 'reports').doc(dailyId(r.uid, r.date)).set(<String, dynamic>{
      ...r.toWriteMap(),
      'at': FieldValue.serverTimestamp(),
      'v': schemaVersion,
    }),
  );

  Future<bool> deleteReport(String tripId, String uid, String date) =>
      commitWrite(_sub(tripId, 'reports').doc(dailyId(uid, date)).delete());

  // ---- joins ----
  Stream<List<JoinIntent>> watchJoins(String tripId, String date) =>
      _sub(tripId, 'joins')
          .where('date', isEqualTo: date)
          .limit(dayLimit)
          .snapshots()
          .map(
            (snap) =>
                [for (final d in snap.docs) JoinIntent.fromMap(d.data())]
                    .whereType<JoinIntent>()
                    .toList(),
          );

  Future<bool> setJoin(String tripId, JoinIntent j) => commitWrite(
    _sub(tripId, 'joins').doc(dailyId(j.uid, j.date)).set(<String, dynamic>{
      ...j.toWriteMap(),
      'at': FieldValue.serverTimestamp(),
      'v': schemaVersion,
    }),
  );

  Future<bool> deleteJoin(String tripId, String uid, String date) =>
      commitWrite(_sub(tripId, 'joins').doc(dailyId(uid, date)).delete());

  // ---- fares ----
  Stream<List<FareReport>> watchFares(String tripId) => _sub(tripId, 'fares')
      .orderBy('at', descending: true)
      .limit(fareLimit)
      .snapshots()
      .map(
        (snap) =>
            [for (final d in snap.docs) FareReport.fromMap(d.data())]
                .whereType<FareReport>()
                .toList(),
      );

  Future<bool> setFare(String tripId, FareReport f) => commitWrite(
    _sub(tripId, 'fares').doc(f.uid).set(<String, dynamic>{
      ...f.toWriteMap(),
      'at': FieldValue.serverTimestamp(),
      'v': schemaVersion,
    }),
  );
}
