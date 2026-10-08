import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/complaint.dart';
import 'write_util.dart';

/// Reads and writes `complaints/{uid}__{tripId}`.
///
/// Only the person who filed a complaint and an administrator can read one,
/// so nothing here is used to show anything publicly.
class ComplaintRepository {
  ComplaintRepository._();
  static final ComplaintRepository instance = ComplaintRepository._();

  static const int schemaVersion = 1;

  /// How many open complaints the admin queue reads at a time.
  static const int queueLimit = 50;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _complaints =>
      _db.collection('complaints');

  /// Files a report, or replaces the one this person already filed about this
  /// listing. Returns true if the server confirmed, false if it was saved on
  /// the phone to upload later.
  Future<bool> submit(ComplaintDraft draft, String uid) {
    final id = complaintId(uid: uid, tripId: draft.trip.id);
    // set(), not update(): the first report creates the document and a later
    // one replaces it, and neither needs to know which case it is.
    return commitWrite(
      _complaints.doc(id).set(<String, dynamic>{
        ...draft.toFields(uid),
        'status': ComplaintStatus.open,
        'at': FieldValue.serverTimestamp(),
        'v': schemaVersion,
      }),
    );
  }

  /// The complaint this person filed about this listing, or null.
  /// One document read. Used only when asked for, never on opening a trip.
  Future<Complaint?> mine({required String uid, required String tripId}) async {
    final snap = await _complaints
        .doc(complaintId(uid: uid, tripId: tripId))
        .get();
    return snap.exists ? Complaint.fromDoc(snap) : null;
  }

  /// The open complaints, newest first, for the admin screen.
  /// Readable only by an admin (firestore.rules), and it needs the composite
  /// index in firestore.indexes.json.
  Stream<List<Complaint>> watchOpen() => _complaints
      .where('status', isEqualTo: ComplaintStatus.open)
      .orderBy('at', descending: true)
      .limit(queueLimit)
      .snapshots()
      .map((snap) => snap.docs.map(Complaint.fromDoc).toList());

  /// Marks a complaint dealt with. Admin only.
  Future<bool> setStatus(String id, String status) => commitWrite(
    _complaints.doc(id).update(<String, dynamic>{'status': status}),
  );
}
