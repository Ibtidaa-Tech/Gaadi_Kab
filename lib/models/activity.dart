import 'package:cloud_firestore/cloud_firestore.dart';

// Traveller activity on a trip (round 3). Stored in subcollections of
// `trips/{tripId}`; field names must match firestore.rules.
//
// One entry per person per trip per day: the document id is
// `{uid}_{YYYY-MM-DD}` (fares: `{uid}`), so a new report replaces the old.

DateTime? _time(Object? v) => v is Timestamp ? v.toDate() : null;

/// What a waiting traveller says.
enum ReportKind { waiting, came, notCame }

ReportKind? reportKindFrom(String? v) {
  for (final k in ReportKind.values) {
    if (k.name == v) return k;
  }
  return null;
}

/// `trips/{tripId}/reports/{uid}_{date}`
class PassengerReport {
  const PassengerReport({
    required this.uid,
    required this.date,
    required this.kind,
    required this.stopIndex,
    required this.place,
    this.at,
  });

  final String uid;
  final String date;
  final ReportKind kind;
  final int stopIndex;
  final String place;
  final DateTime? at;

  static PassengerReport? fromMap(Map<String, dynamic> m) {
    final kind = reportKindFrom(m['kind'] as String?);
    if (kind == null) return null;
    return PassengerReport(
      uid: (m['uid'] as String?) ?? '',
      date: (m['date'] as String?) ?? '',
      kind: kind,
      stopIndex: (m['stopIndex'] as num?)?.toInt() ?? 0,
      place: (m['place'] as String?) ?? '',
      at: _time(m['at']),
    );
  }

  Map<String, dynamic> toWriteMap() => <String, dynamic>{
    'uid': uid,
    'date': date,
    'kind': kind.name,
    'stopIndex': stopIndex,
    'place': place,
  };
}

/// `trips/{tripId}/joins/{uid}_{date}` - "I'll join with N people".
/// Interest only: nobody is bound, nothing is paid.
///
/// Privacy: [male] / [female] are stored ONLY when [showGender] is true
/// (the passenger chose to let the driver see them). Firestore can't hide
/// a field from readers, so a count the passenger didn't share is never
/// saved at all.
class JoinIntent {
  const JoinIntent({
    required this.uid,
    required this.date,
    required this.people,
    required this.stopIndex,
    required this.place,
    required this.showGender,
    this.male,
    this.female,
    this.at,
  });

  final String uid;
  final String date;
  final int people;
  final int stopIndex;
  final String place;
  final bool showGender;
  final int? male;
  final int? female;
  final DateTime? at;

  static JoinIntent? fromMap(Map<String, dynamic> m) {
    final people = (m['people'] as num?)?.toInt();
    if (people == null || people < 1) return null;
    final show = (m['showGender'] as bool?) ?? false;
    return JoinIntent(
      uid: (m['uid'] as String?) ?? '',
      date: (m['date'] as String?) ?? '',
      people: people,
      stopIndex: (m['stopIndex'] as num?)?.toInt() ?? 0,
      place: (m['place'] as String?) ?? '',
      showGender: show,
      male: show ? (m['male'] as num?)?.toInt() : null,
      female: show ? (m['female'] as num?)?.toInt() : null,
      at: _time(m['at']),
    );
  }

  Map<String, dynamic> toWriteMap() => <String, dynamic>{
    'uid': uid,
    'date': date,
    'people': people,
    'stopIndex': stopIndex,
    'place': place,
    'showGender': showGender,
    if (showGender) 'male': male ?? 0,
    if (showGender) 'female': female ?? 0,
  };
}

/// `trips/{tripId}/fares/{uid}` - what a traveller actually paid.
class FareReport {
  const FareReport({
    required this.uid,
    required this.amount,
    required this.fromIndex,
    required this.toIndex,
    required this.fromPlace,
    required this.toPlace,
    required this.date,
    this.at,
  });

  final String uid;
  final int amount;
  final int fromIndex;
  final int toIndex;
  final String fromPlace;
  final String toPlace;
  final String date;
  final DateTime? at;

  static FareReport? fromMap(Map<String, dynamic> m) {
    final amount = (m['amount'] as num?)?.toInt();
    if (amount == null) return null;
    return FareReport(
      uid: (m['uid'] as String?) ?? '',
      amount: amount,
      fromIndex: (m['fromIndex'] as num?)?.toInt() ?? 0,
      toIndex: (m['toIndex'] as num?)?.toInt() ?? 0,
      fromPlace: (m['fromPlace'] as String?) ?? '',
      toPlace: (m['toPlace'] as String?) ?? '',
      date: (m['date'] as String?) ?? '',
      at: _time(m['at']),
    );
  }

  Map<String, dynamic> toWriteMap() => <String, dynamic>{
    'uid': uid,
    'amount': amount,
    'fromIndex': fromIndex,
    'toIndex': toIndex,
    'fromPlace': fromPlace,
    'toPlace': toPlace,
    'date': date,
  };
}
