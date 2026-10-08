import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// Deletes an account and its data, as Google Play requires of any app that
/// lets people create accounts, and as the Digital Personal Data Protection
/// Act, 2023 requires on withdrawal of consent.
///
/// Order matters. A trip's reports, joins and fares are deleted before the
/// trip itself, because the rule that lets a driver clear them reads the trip
/// document to check who owns it.
///
/// This needs a live connection: it reads before it writes, and a queued
/// offline delete would leave the job half done. The caller shows a clear
/// message when there is no signal.
class AccountDeletionService {
  AccountDeletionService._();
  static final AccountDeletionService instance = AccountDeletionService._();

  /// Firestore's own ceiling is 500 operations per batch.
  static const int _batchLimit = 400;

  /// Safety valve, so a runaway loop cannot spin for ever.
  static const int _maxPages = 40;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Deletes everything belonging to [uid] and signs out.
  /// Returns how many documents were removed, for the confirmation message.
  Future<int> deleteEverything(String uid) async {
    var removed = 0;

    // 1. The person's own trips, each with its traveller activity.
    final myTrips = await _db
        .collection('trips')
        .where('driverId', isEqualTo: uid)
        .get();
    for (final trip in myTrips.docs) {
      for (final sub in const ['reports', 'joins', 'fares']) {
        removed += await _deleteQuery(trip.reference.collection(sub));
      }
    }
    removed += await _deleteRefs(myTrips.docs.map((d) => d.reference).toList());

    // 2. What they posted on other people's trips.
    for (final group in const ['reports', 'joins', 'fares']) {
      removed += await _deleteQuery(
        _db.collectionGroup(group).where('uid', isEqualTo: uid),
      );
    }

    // 3. Complaints they filed about other people's listings (round 6).
    // A complaint carries their uid, so it is their data and goes with the
    // account. Complaints other people filed about their listings are not
    // theirs to delete, and stay.
    removed += await _deleteQuery(
      _db.collection('complaints').where('uid', isEqualTo: uid),
    );

    // 4. Driver profile and the private contact record under it.
    removed += await _deleteRefs([
      _db.collection('drivers').doc(uid).collection('private').doc('contact'),
      _db.collection('drivers').doc(uid),
      _db.collection('consents').doc(uid),
    ]);

    await AuthService.instance.signOut();
    return removed;
  }

  /// Deletes every document a query returns, a page at a time.
  Future<int> _deleteQuery(Query<Map<String, dynamic>> query) async {
    var removed = 0;
    for (var page = 0; page < _maxPages; page++) {
      final snap = await query.limit(_batchLimit).get();
      if (snap.docs.isEmpty) break;
      removed += await _deleteRefs(snap.docs.map((d) => d.reference).toList());
      if (snap.docs.length < _batchLimit) break;
    }
    return removed;
  }

  Future<int> _deleteRefs(List<DocumentReference<Map<String, dynamic>>> refs) async {
    if (refs.isEmpty) return 0;
    final batch = _db.batch();
    for (final ref in refs) {
      batch.delete(ref);
    }
    await batch.commit();
    return refs.length;
  }
}
