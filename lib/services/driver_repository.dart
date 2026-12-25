import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/driver_profile.dart';
import 'write_util.dart';

/// Reads and writes `drivers/{uid}` and `drivers/{uid}/private/contact`.
class DriverRepository {
  DriverRepository._();
  static final DriverRepository instance = DriverRepository._();

  /// Schema version stored on every driver doc (see VERSIONING.md).
  static const int schemaVersion = 1;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _driver(String uid) =>
      _db.collection('drivers').doc(uid);

  DocumentReference<Map<String, dynamic>> _contact(String uid) =>
      _driver(uid).collection('private').doc('contact');

  /// Emits null while the person has no driver profile.
  Stream<DriverProfile?> watch(String uid) =>
      _driver(uid)
          .snapshots()
          .map((snap) => snap.exists ? DriverProfile.fromDoc(snap) : null);

  /// The profile once, or null if this person is not a registered driver.
  /// One document read — used when a driver claims an unverified route, so
  /// nothing is read until they tap the button.
  Future<DriverProfile?> getOne(String uid) async {
    final snap = await _driver(uid).get();
    return snap.exists ? DriverProfile.fromDoc(snap) : null;
  }

  Future<String?> getPhone(String uid) async {
    final snap = await _contact(uid).get();
    return snap.data()?['phone'] as String?;
  }

  /// Creates or updates the profile and the private phone number in one
  /// atomic batch. Returns false if saved on the phone only (no signal).
  Future<bool> save({
    required DriverProfile profile,
    required String phone,
    required bool isNew,
  }) async {
    final batch = _db.batch();
    final ref = _driver(profile.uid);
    if (isNew) {
      batch.set(ref, <String, dynamic>{
        ...profile.editableFields(),
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'v': schemaVersion,
      });
    } else {
      batch.update(ref, <String, dynamic>{
        ...profile.editableFields(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    batch.set(_contact(profile.uid), <String, dynamic>{
      'phone': phone,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return commitWrite(batch.commit());
  }
}
