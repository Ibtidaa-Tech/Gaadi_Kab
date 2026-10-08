import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/place_key.dart';
import '../logic/schedule.dart';
import 'area.dart';
import 'live_status.dart';
import 'trip_author.dart';
import 'trip_source.dart';
import 'vehicle_type.dart';

/// One stop on a route. [place] is the town/village (used for search);
/// [spot] is the exact pick-up point (display only); [time] is 'HH:mm';
/// [area] is the stop's state and district (round 2; empty on older trips).
class Stop {
  const Stop({
    required this.place,
    this.spot = '',
    this.time,
    this.area = Area.empty,
  });

  final String place;
  final String spot;
  final String? time;
  final Area area;

  String get key => placeKey(place);

  Map<String, dynamic> toMap() => <String, dynamic>{
    'place': place,
    'spot': spot,
    if (time != null) 'time': time,
    if (area.state.trim().isNotEmpty) 'state': area.state.trim(),
    if (area.district.trim().isNotEmpty) 'district': area.district.trim(),
  };

  factory Stop.fromMap(Map<String, dynamic> m) => Stop(
    place: (m['place'] as String?) ?? '',
    spot: (m['spot'] as String?) ?? '',
    time: m['time'] as String?,
    area: Area(
      state: (m['state'] as String?) ?? '',
      district: (m['district'] as String?) ?? '',
    ),
  );
}

/// A posted trip: `trips/{tripId}`. Field list and limits must match
/// validTrip() in firestore.rules.
class Trip {
  const Trip({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.source,
    required this.vehicleType,
    required this.vehicleLocalName,
    required this.vehicleNumber,
    required this.seats,
    required this.stops,
    required this.scheduleKind,
    required this.days,
    required this.date,
    required this.timing,
    required this.departTime,
    required this.windowStart,
    required this.windowEnd,
    required this.fare,
    required this.notes,
    required this.active,
    required this.updatedAt,
    this.area = Area.empty,
    this.live,
    this.operatorName = '',
  });

  final String id;

  /// Who controls this entry: the driver who posted it, or the person who
  /// added it as a route they know. Used for ownership everywhere.
  final String driverId;

  /// The driver's name. Empty for a route added by a traveller or by an
  /// administrator - we do not publish the adder's name (round 5).
  final String driverName;

  /// Who put this trip in the app. Only a driver's own trips count as
  /// verified; the rest are labelled in the app.
  final TripSource source;

  /// Bus service or operator, when the adder knows it. Round 5, and only
  /// really useful on routes a driver has not claimed.
  final String operatorName;

  bool get isVerified => source == TripSource.driver;
  final VehicleType vehicleType;
  final String vehicleLocalName;
  final String vehicleNumber;
  final int seats;
  final List<Stop> stops;
  final ScheduleKind scheduleKind;
  final List<int> days;
  final String? date;
  final TimingKind timing;
  final String? departTime;
  final String? windowStart;
  final String? windowEnd;
  final int? fare;
  final String notes;
  final bool active;
  final DateTime? updatedAt;

  /// State and district where the trip starts (round 2; empty on older trips).
  final Area area;

  /// The driver's latest status. Use [liveOn] to get it only for a given day.
  final LiveStatus? live;

  /// Today's status, or null if the driver hasn't set one for [day].
  LiveStatus? liveOn(DateTime day) {
    final l = live;
    return (l != null && l.isFor(day)) ? l : null;
  }

  factory Trip.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final rawStops = (d['stops'] as List<dynamic>?) ?? const <dynamic>[];
    final rawDays = (d['days'] as List<dynamic>?) ?? const <dynamic>[];
    final ts = d['updatedAt'];
    return Trip(
      id: doc.id,
      driverId: (d['driverId'] as String?) ?? '',
      driverName: (d['driverName'] as String?) ?? '',
      source: tripSourceFrom(d['source'] as String?),
      operatorName: (d['operatorName'] as String?) ?? '',
      vehicleType: VehicleType.fromValue(d['vehicleType'] as String?),
      vehicleLocalName: (d['vehicleLocalName'] as String?) ?? '',
      vehicleNumber: (d['vehicleNumber'] as String?) ?? '',
      seats: (d['seats'] as num?)?.toInt() ?? 0,
      stops: rawStops
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => Stop.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      scheduleKind: scheduleKindFrom(d['scheduleKind'] as String?),
      days: rawDays.whereType<num>().map((n) => n.toInt()).toList(),
      date: d['date'] as String?,
      timing: timingKindFrom(d['timing'] as String?),
      departTime: d['departTime'] as String?,
      windowStart: d['windowStart'] as String?,
      windowEnd: d['windowEnd'] as String?,
      fare: (d['fare'] as num?)?.toInt(),
      notes: (d['notes'] as String?) ?? '',
      active: (d['active'] as bool?) ?? false,
      updatedAt: ts is Timestamp ? ts.toDate() : null,
      area: Area(
        state: (d['state'] as String?) ?? '',
        district: (d['district'] as String?) ?? '',
      ),
      live: LiveStatus.fromMap(d['live']),
    );
  }

  String get fromPlace => stops.isEmpty ? '' : stops.first.place;
  String get toPlace => stops.isEmpty ? '' : stops.last.place;

  bool runsOn(DateTime day) =>
      runsOnDay(kind: scheduleKind, days: days, date: date, day: day);

  bool isPast(DateTime today) =>
      isPastOneOff(kind: scheduleKind, date: date, today: today);

  /// Index of the first stop whose place matches [key], or -1.
  int indexOfKey(String key) => stops.indexWhere((s) => s.key == key);

  /// 'HH:mm' at stop [i] for fixed-time trips, or null if not given.
  String? timeAtStop(int i) {
    if (timing != TimingKind.fixed || i < 0 || i >= stops.length) return null;
    if (i == 0) return departTime ?? stops.first.time;
    return stops[i].time;
  }

  TripDraft toDraft() => TripDraft(
    stops: stops,
    scheduleKind: scheduleKind,
    days: days,
    date: date,
    timing: timing,
    windowStart: windowStart,
    windowEnd: windowEnd,
    fare: fare,
    notes: notes,
  );
}

/// What the driver fills in on the trip form.
class TripDraft {
  const TripDraft({
    required this.stops,
    required this.scheduleKind,
    required this.days,
    required this.date,
    required this.timing,
    required this.windowStart,
    required this.windowEnd,
    required this.fare,
    required this.notes,
  });

  final List<Stop> stops;
  final ScheduleKind scheduleKind;
  final List<int> days;
  final String? date;
  final TimingKind timing;
  final String? windowStart;
  final String? windowEnd;
  final int? fare;
  final String notes;

  /// Data written to Firestore (without driverId/source/active/timestamps,
  /// which TripRepository adds). Keys that don't apply to this schedule,
  /// timing or author are left out here; TripRepository deletes them on
  /// update, so a stored trip always matches firestore.rules.
  Map<String, dynamic> toFields(TripAuthor author) {
    final cleanStops = stops
        .map(
          (s) => Stop(
            place: s.place.trim(),
            spot: s.spot.trim(),
            time: timing == TimingKind.fixed ? s.time : null,
            area: s.area,
          ),
        )
        .toList();
    final keys = cleanStops.map((s) => s.key).toList();
    final sortedDays = days.toSet().toList()..sort();
    final startArea = cleanStops.first.area;
    return <String, dynamic>{
      // A driver's name is shown on their own trips. For a route somebody
      // added because they know it, nothing identifying the adder is stored.
      if (author.name.isNotEmpty) 'driverName': author.name,
      if (author.operatorName.isNotEmpty) 'operatorName': author.operatorName,
      'state': startArea.state.trim(),
      'district': startArea.district.trim(),
      'vehicleType': author.vehicleType.value,
      'vehicleLocalName': author.vehicleLocalName,
      // A traveller adding a route they know has no vehicle number or seat
      // count to give, so those keys are left out entirely.
      if (author.vehicleNumber.isNotEmpty) 'vehicleNumber': author.vehicleNumber,
      if (author.seats > 0) 'seats': author.seats,
      'stops': cleanStops.map((s) => s.toMap()).toList(),
      'stopKeys': keys,
      'pairKeys': pairKeysFor(keys),
      // Every district on the route, so browsing a district finds the routes
      // that pass through it and not only the ones that start in it.
      'districtKeys': districtKeysFor(
        cleanStops
            .map((s) => districtKey(s.area.state, s.area.district))
            .toList(),
      ),
      'scheduleKind': scheduleKindValue(scheduleKind),
      if (scheduleKind == ScheduleKind.daily) 'days': sortedDays,
      if (scheduleKind == ScheduleKind.once) 'date': date,
      'timing': timingKindValue(timing),
      if (timing == TimingKind.fixed) 'departTime': cleanStops.first.time,
      if (timing == TimingKind.whenFull) 'windowStart': windowStart,
      if (timing == TimingKind.whenFull) 'windowEnd': windowEnd,
      'fare': fare,
      'notes': notes.trim(),
    };
  }
}
