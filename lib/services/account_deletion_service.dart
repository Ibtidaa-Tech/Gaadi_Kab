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

  /// Deletes everything belonging to [uid], then the sign-in itself.
  /// Returns how many documents were removed, or null if the person backed
  /// out of confirming who they are.
  Future<int?> deleteEverything(String uid) async {
    // Google asks for a fresh sign-in before an account can be deleted. Asked
    // first, so nothing is half done if the person changes their mind.
    final user = await AuthService.instance.signInWithGoogle();
    if (user == null) return null;
    if (user.uid != uid) throw StateError('Sign in with the same account.');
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

    // 3. Their word on other people's timings. The count on the route goes
    // down with it, in the same step, as firestore.rules asks.
    final words = await _db
        .collectionGroup('confirms')
        .where('uid', isEqualTo: uid)
        .get();
    for (final word in words.docs) {
      final trip = word.reference.parent.parent!;
      final batch = _db.batch()..delete(word.reference);
      if ((await trip.get()).exists) {
        final field = word.data()['ok'] == true ? 'okCount' : 'wrongCount';
        batch.update(trip, {field: FieldValue.increment(-1)});
      }
      await batch.commit();
      removed++;
    }
    removed += await _deleteQuery(
      _db.collectionGroup('fixes').where('uid', isEqualTo: uid),
    );

    // 4. Complaints they filed about other people's listings.
    // A complaint carries their uid, so it is their data and goes with the
    // account. Complaints other people filed about their listings are not
    // theirs to delete, and stay.
    removed += await _deleteQuery(
      _db.collection('complaints').where('uid', isEqualTo: uid),
    );

    // 5. Driver profile and the phone number under it. A blocked profile
    // stays, so that blocking cannot be undone by signing up again.
    final driver = _db.collection('drivers').doc(uid);
    final profile = await driver.get();
    removed += await _deleteRefs([
      if (profile.exists) driver.collection('private').doc('contact'),
      if (profile.exists && profile.data()?['status'] == 'active') driver,
      _db.collection('consents').doc(uid),
    ]);

    await user.delete();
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

  Future<int> _deleteRefs(
    List<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
    if (refs.isEmpty) return 0;
    final batch = _db.batch();
    for (final ref in refs) {
      batch.delete(ref);
    }
    await batch.commit();
    return refs.length;
  }
}
