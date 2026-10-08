import 'package:cloud_firestore/cloud_firestore.dart';

/// What an administrator can do to somebody else's data.
///
/// Every one of these is allowed by a rule in `firestore.rules` that checks
/// `admins/{uid}` exists, and each rule limits which fields may change — an
/// admin can hide a listing but cannot quietly rewrite its timings.
class AdminActions {
  AdminActions._();
  static final AdminActions instance = AdminActions._();

  /// Firestore's own ceiling is 500 writes per batch; well under it.
  static const int _batchLimit = 400;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Blocks a driver and hides every trip they posted, so travellers stop
  /// seeing timings from an account we no longer trust.
  ///
  /// Returns how many listings were hidden. Blocking the account comes
  /// first: if the trips fail halfway, the account is already stopped from
  /// posting more, which is the half that matters.
  Future<int> blockDriver(String uid) async {
    await _db.collection('drivers').doc(uid).update(<String, dynamic>{
      'status': 'blocked',
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return _setAllTrips(uid, active: false);
  }

  /// Unblocks a driver. Their listings are **not** brought back
  /// automatically: by now some of them are probably out of date, and the
  /// driver resuming each one themselves is the honest way round.
  Future<void> unblockDriver(String uid) =>
      _db.collection('drivers').doc(uid).update(<String, dynamic>{
        'status': 'active',
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Hides (or restores) every trip belonging to one account.
  ///
  /// Filtered on `active` in Dart rather than in the query, so this needs no
  /// composite index — one account's trips are a handful of documents.
  Future<int> _setAllTrips(String uid, {required bool active}) async {
    final snap = await _db
        .collection('trips')
        .where('driverId', isEqualTo: uid)
        .limit(_batchLimit)
        .get();
    final todo = snap.docs
        .where((d) => (d.data()['active'] as bool?) != active)
        .toList();
    if (todo.isEmpty) return 0;
    final batch = _db.batch();
    for (final doc in todo) {
      batch.update(doc.reference, <String, dynamic>{
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    return todo.length;
  }

  /// Whether this driver is currently blocked, for the admin screen's label.
  /// One document read, only when asked for.
  Future<bool> isBlocked(String uid) async {
    final snap = await _db.collection('drivers').doc(uid).get();
    return (snap.data()?['status'] as String?) == 'blocked';
  }
}
