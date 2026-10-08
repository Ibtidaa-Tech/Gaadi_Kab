import 'package:cloud_firestore/cloud_firestore.dart';

import '../l10n/strings.dart';
import 'trip.dart';
import 'trip_source.dart';

/// Why somebody is reporting a listing.
///
/// `personalInfo` is kept separate from `spam` on purpose: somebody else's
/// phone number or name in a listing has to be taken down quickly, and an
/// admin should be able to see those first.
enum ComplaintReason {
  wrongTiming('wrongTiming'),
  notRunning('notRunning'),
  doesNotExist('doesNotExist'),
  wrongFare('wrongFare'),
  unsafe('unsafe'),
  personalInfo('personalInfo'),
  duplicate('duplicate'),
  spam('spam'),
  other('other');

  const ComplaintReason(this.value);

  /// What is stored in Firestore. Must match complaintReasons() in
  /// firestore.rules.
  final String value;

  String label(S s) => switch (this) {
    ComplaintReason.wrongTiming => s.reasonWrongTiming,
    ComplaintReason.notRunning => s.reasonNotRunning,
    ComplaintReason.doesNotExist => s.reasonDoesNotExist,
    ComplaintReason.wrongFare => s.reasonWrongFare,
    ComplaintReason.unsafe => s.reasonUnsafe,
    ComplaintReason.personalInfo => s.reasonPersonalInfo,
    ComplaintReason.duplicate => s.reasonDuplicate,
    ComplaintReason.spam => s.reasonSpam,
    ComplaintReason.other => s.reasonOther,
  };
}

ComplaintReason? complaintReasonFrom(String? value) {
  for (final r in ComplaintReason.values) {
    if (r.value == value) return r;
  }
  // Unlike a trip's source, there is no safe default here: an unreadable
  // reason must not be silently turned into a different complaint.
  return null;
}

/// The document id: one complaint per person per trip, for ever.
///
/// Deterministic on purpose. Somebody who taps Report twice, or reports the
/// same listing again months later, overwrites their own entry instead of
/// filling the queue with copies, and no counting or cleanup is needed.
String complaintId({required String uid, required String tripId}) =>
    '${uid}__$tripId';

/// Where a complaint has got to. Only an admin can move it off [open].
abstract final class ComplaintStatus {
  static const String open = 'open';
  static const String done = 'done';

  /// Must match the list in validComplaint() in firestore.rules.
  static const List<String> all = [open, done];
}

/// A report about one listing: `complaints/{uid}__{tripId}`.
///
/// Not to be confused with `trips/{tripId}/reports/{...}`, which is a
/// traveller saying what is happening at a stop today. This is a complaint
/// about the listing itself, and only the person who filed it and an
/// administrator can read it.
class Complaint {
  const Complaint({
    required this.id,
    required this.uid,
    required this.tripId,
    required this.driverId,
    required this.source,
    required this.reason,
    required this.details,
    required this.status,
    required this.at,
    this.fromPlace = '',
    this.toPlace = '',
  });

  final String id;

  /// Who filed it.
  final String uid;
  final String tripId;

  /// Who owns the reported listing, so an admin can group complaints by
  /// driver without reading every trip.
  final String driverId;

  /// Whether the reported listing was posted by its driver or added by
  /// somebody else. Saves the admin a lookup.
  final TripSource source;
  final ComplaintReason reason;
  final String details;

  /// [ComplaintStatus.open] when filed. Only an admin can move it on.
  final String status;
  final DateTime? at;

  /// Where the reported listing runs, copied in when the report is filed.
  /// Kept here so the admin queue can show fifty complaints without reading
  /// fifty trip documents. Empty on complaints filed before round 7.
  final String fromPlace;
  final String toPlace;

  /// "Pupri → Patna", or the trip id when the places were not copied in.
  String get route => (fromPlace.isEmpty || toPlace.isEmpty)
      ? tripId
      : '$fromPlace → $toPlace';

  factory Complaint.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final at = d['at'];
    return Complaint(
      id: doc.id,
      uid: (d['uid'] as String?) ?? '',
      tripId: (d['tripId'] as String?) ?? '',
      driverId: (d['driverId'] as String?) ?? '',
      source: tripSourceFrom(d['source'] as String?),
      reason: complaintReasonFrom(d['reason'] as String?) ??
          ComplaintReason.other,
      details: (d['details'] as String?) ?? '',
      status: (d['status'] as String?) ?? ComplaintStatus.open,
      at: at is Timestamp ? at.toDate() : null,
      fromPlace: (d['fromPlace'] as String?) ?? '',
      toPlace: (d['toPlace'] as String?) ?? '',
    );
  }
}

/// What the report sheet fills in.
class ComplaintDraft {
  const ComplaintDraft({
    required this.reason,
    required this.details,
    required this.trip,
  });

  final ComplaintReason reason;
  final String details;
  final Trip trip;

  /// Field list and limits must match validComplaint() in firestore.rules.
  /// `at`, `status` and `v` are added by ComplaintRepository.
  Map<String, dynamic> toFields(String uid) => <String, dynamic>{
    'uid': uid,
    'tripId': trip.id,
    'driverId': trip.driverId,
    'source': trip.source.name,
    'reason': reason.value,
    if (details.trim().isNotEmpty) 'details': details.trim(),
    // Copied in so the admin queue can show what the complaint is about
    // without reading the trip. Trimmed to the 60 the rules allow.
    if (trip.fromPlace.trim().isNotEmpty)
      'fromPlace': _short(trip.fromPlace),
    if (trip.toPlace.trim().isNotEmpty) 'toPlace': _short(trip.toPlace),
  };

  static String _short(String place) {
    final t = place.trim();
    return t.length <= 60 ? t : t.substring(0, 60);
  }
}
