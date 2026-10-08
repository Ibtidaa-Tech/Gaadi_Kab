import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/schedule.dart';

/// What the driver says about today's trip.
enum LiveState { onTime, delayed, cancelled, rescheduled, diverted }

LiveState? liveStateFrom(String? v) {
  for (final s in LiveState.values) {
    if (s.name == v) return s;
  }
  return null;
}

/// Today's status, stored on the trip as the map `live`.
/// Only shown on the [date] it was set for, so yesterday's "cancelled"
/// never shows today. Field names must match validLive() in firestore.rules.
class LiveStatus {
  const LiveStatus({
    required this.date,
    required this.state,
    this.delayMin,
    this.newTime,
    this.note = '',
    this.at,
  });

  /// 'YYYY-MM-DD' (phone's local date when the driver set it).
  final String date;
  final LiveState state;

  /// Minutes late, for [LiveState.delayed].
  final int? delayMin;

  /// New departure 'HH:mm', for [LiveState.rescheduled].
  final String? newTime;

  /// Free text: the diverted route, or any reason. Up to 120 characters.
  final String note;

  /// When the driver saved it (server time). Null until the write is confirmed.
  final DateTime? at;

  bool isFor(DateTime day) => date == isoDate(day);

  static LiveStatus? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final state = liveStateFrom(m['state'] as String?);
    final date = m['date'] as String?;
    if (state == null || date == null) return null;
    final at = m['at'];
    return LiveStatus(
      date: date,
      state: state,
      delayMin: (m['delayMin'] as num?)?.toInt(),
      newTime: m['newTime'] as String?,
      note: (m['note'] as String?) ?? '',
      at: at is Timestamp ? at.toDate() : null,
    );
  }

  /// Map written to Firestore. `at` is set to server time by the repository.
  Map<String, dynamic> toWriteMap() => <String, dynamic>{
    'date': date,
    'state': state.name,
    if (state == LiveState.delayed && delayMin != null) 'delayMin': delayMin,
    if (state == LiveState.rescheduled && newTime != null) 'newTime': newTime,
    if (note.trim().isNotEmpty) 'note': note.trim(),
  };
}
