import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../engine/sound.dart';
import '../logic/place_key.dart';
import '../logic/schedule.dart';
import '../logic/trust.dart';
import '../models/area.dart';
import '../models/live_status.dart';
import '../models/trip.dart';
import '../models/trip_author.dart';
import 'config_service.dart';
import 'place_repository.dart';
import 'write_util.dart';

/// Reads and writes `trips/{tripId}`.
///
/// Cost note (Firestore bills per document read):
/// - one search reads at most [searchLimit] trips;
/// - "My trips" streams only the driver's own trips.
class TripRepository {
  TripRepository._();
  static final TripRepository instance = TripRepository._();

  static const int schemaVersion = 1;
  static const int searchLimit = 50;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _trips =>
      _db.collection('trips');

  /// Active trips that pass [from] and later [to]. Names match by sound, so
  /// "Pupri" finds "पुपरी". Trips whose names are only close come separately.
  /// Needs the composite index in firestore.indexes.json (pairKeys + active).
  Future<({List<Trip> same, List<Trip> similar})> search(
    String from,
    String to, {
    DateTime? day,
    bool savedOnly = false,
  }) async {
    final keys = <String>{
      bonesPair(from, to),
      pairKey(placeKey(from), placeKey(to)), // trips saved by the first version
    }.toList();
    final query = _trips
        .where('pairKeys', arrayContainsAny: keys)
        .where('active', isEqualTo: true)
        .limit(searchLimit);
    final snap = await _read(query, savedOnly);
    final found = rankResults(
      snap.docs.map(Trip.fromDoc).toList(),
      from,
      day ?? DateTime.now(),
    );
    return splitByName(found, from, to);
  }

  /// Low data mode reads what this phone already has, and asks the server
  /// only when there is nothing.
  Future<QuerySnapshot<Map<String, dynamic>>> _read(
    Query<Map<String, dynamic>> query,
    bool savedOnly,
  ) async {
    if (savedOnly) {
      try {
        final kept = await query.get(const GetOptions(source: Source.cache));
        if (kept.docs.isNotEmpty) return kept;
      } catch (_) {
        // Nothing kept: ask the server.
      }
    }
    return query.get();
  }

  static ({List<Trip> same, List<Trip> similar}) splitByName(
    List<Trip> found,
    String from,
    String to,
  ) {
    final same = <Trip>[];
    final similar = <Trip>[];
    for (final t in found) {
      if (t.serves(from, to)) {
        same.add(t);
      } else {
        final a = t.indexOfPlace(from);
        final b = t.indexOfPlace(to);
        if (a >= 0 && b > a) similar.add(t);
      }
    }
    return (same: same, similar: similar);
  }

  /// How many routes a district browse reads. Opening the home screen used
  /// to cost nothing; with a district chosen it costs one read per route
  /// shown, so this is deliberately smaller than [searchLimit].
  static const int browseLimit = 30;

  /// Every active route that touches one district, in the same order a search
  /// would show them. Needs the districtKeys composite index.
  ///
  /// Trips saved before round 9 have no `districtKeys` and will not appear
  /// until they are opened and saved again — array-contains cannot match a
  /// field that is not there.
  Future<List<Trip>> browseDistrict(Area area, {bool savedOnly = false}) async {
    final key = districtKey(area.state, area.district);
    if (key.isEmpty) return const [];
    final snap = await _read(
      _trips
          .where('districtKeys', arrayContains: key)
          .where('active', isEqualTo: true)
          .limit(browseLimit),
      savedOnly,
    );
    // No "from" to sort by, so the first stop's time is used.
    return rankResults(
      snap.docs.map(Trip.fromDoc).toList(),
      '',
      DateTime.now(),
    );
  }

  /// Drops trips whose day has passed and puts the rest in the order the
  /// traveller should read them. Separate from [search] so the ordering can
  /// be tested without Firestore.
  static List<Trip> rankResults(List<Trip> found, String from, DateTime now) {
    final drivers = ConfigService.instance.driversOn.value;
    final trips = found
        .where((t) => !t.isPast(now) && (drivers || !t.isVerified))
        .toList();
    final clock = now.hour * 60 + now.minute;
    int start(Trip t) => from.isEmpty ? 0 : t.indexOfPlace(from);
    // Then by time at the traveller's starting place.
    int sortTime(Trip t) =>
        t.nextAt(start(t), clock) ??
        minutesOf(t.timeAtStop(start(t))) ??
        minutesOf(t.windowStart) ??
        24 * 60;

    // Still to come today, then already gone, then cancelled, then not today.
    int rank(Trip t) {
      if (!t.runsOn(now)) return 3;
      if (t.liveOn(now)?.state == LiveState.cancelled) return 2;
      return t.nextAt(start(t), clock) == null ? 1 : 0;
    }

    trips.sort((a, b) {
      final ra = rank(a);
      final rb = rank(b);
      if (ra != rb) return ra - rb;
      // A driver's own posting ranks above a route somebody else added, and
      // a timing people say is wrong goes below the rest.
      if (a.isVerified != b.isVerified) return a.isVerified ? -1 : 1;
      final wa = trustOf(a, now) == Trust.doubtful;
      final wb = trustOf(b, now) == Trust.doubtful;
      if (wa != wb) return wa ? 1 : -1;
      return sortTime(a) - sortTime(b);
    });
    return trips;
  }

  /// One trip, live - used by the details screen so status changes show
  /// without searching again.
  Stream<Trip?> watchOne(String tripId) => _trips
      .doc(tripId)
      .snapshots()
      .map((snap) => snap.exists ? Trip.fromDoc(snap) : null);

  /// The signed-in driver's own postings (active and paused).
  ///
  /// A driver who also added a route for somebody else's vehicle has that
  /// route under the same uid, but it must not appear here: "My trips" offers
  /// editing and a daily status, and firestore.rules rejects both on a route
  /// whose source is not 'driver'. The adder deletes such a route from the
  /// route's own screen, like anybody else. Filtered after reading, so it
  /// costs nothing extra.
  Stream<List<Trip>> watchMine(String uid) =>
      _trips.where('driverId', isEqualTo: uid).snapshots().map((snap) {
        final list = snap.docs
            .map(Trip.fromDoc)
            .where((t) => t.isVerified)
            .toList();
        list.sort((a, b) {
          if (a.active != b.active) return a.active ? -1 : 1;
          return a.fromPlace.compareTo(b.fromPlace);
        });
        return list;
      });

  /// Routes this person added because they know them.
  Stream<List<Trip>> watchAdded(String uid) =>
      _trips.where('driverId', isEqualTo: uid).snapshots().map((snap) {
        final list = snap.docs
            .map(Trip.fromDoc)
            .where((t) => !t.isVerified)
            .toList();
        list.sort(
          (a, b) => (b.updatedAt ?? DateTime(2100)).compareTo(
            a.updatedAt ?? DateTime(2100),
          ),
        );
        return list;
      });

  /// Saves a new trip.
  ///
  /// `confirmed` is true if the server took it, false if it is queued on the
  /// phone to upload later (no signal). `id` is the new trip's id, which the
  /// claim flow needs — it is made on the phone, so it is known either way.
  Future<({bool confirmed, String id})> create(
    TripDraft draft,
    TripAuthor author,
  ) async {
    final ref = _trips.doc(); // id made on the phone, so this works offline
    final confirmed = await commitWrite(
      ref.set(<String, dynamic>{
        ...draft.toFields(author),
        'driverId': author.uid,
        'source': author.source.name,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'v': schemaVersion,
      }),
    );
    // Not awaited: suggestions must never hold up saving the trip.
    unawaited(PlaceRepository.instance.recordStops(draft.stops));
    return (confirmed: confirmed, id: ref.id);
  }

  /// Replaces the editable fields. Keys that no longer apply (e.g. 'date'
  /// after switching to a regular route) are deleted so the stored trip
  /// always matches firestore.rules.
  Future<bool> update(String tripId, TripDraft draft, TripAuthor author) async {
    final fields = draft.toFields(author);
    // Anything the new version does not set must be removed, or the stored
    // trip stops matching firestore.rules.
    const optionalKeys = <String>[
      'days',
      'date',
      'departTime',
      'windowStart',
      'windowEnd',
      'everyMin',
      'driverName',
      'operatorName',
      'vehicleNumber',
      'seats',
    ];
    final confirmed = await commitWrite(
      _trips.doc(tripId).update(<String, dynamic>{
        ...fields,
        for (final k in optionalKeys)
          if (!fields.containsKey(k)) k: FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
    // Not awaited: suggestions must never hold up saving the trip.
    unawaited(PlaceRepository.instance.recordStops(draft.stops));
    return confirmed;
  }

  /// Sets today's status. Replaces any earlier status on this trip.
  Future<bool> setLive(String tripId, LiveStatus status) {
    return commitWrite(
      _trips.doc(tripId).update(<String, dynamic>{
        'live': <String, dynamic>{
          ...status.toWriteMap(),
          'at': FieldValue.serverTimestamp(),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  /// Removes a trip completely. Used by whoever added an unverified route,
  /// and by an admin.
  Future<bool> delete(String tripId) =>
      commitWrite(_trips.doc(tripId).delete());

  /// One trip by id, or null. Used by the admin screen to open the listing a
  /// complaint is about.
  Future<Trip?> getOne(String tripId) async {
    final snap = await _trips.doc(tripId).get();
    return snap.exists ? Trip.fromDoc(snap) : null;
  }

  /// A driver claiming an unverified route somebody added for their vehicle:
  /// hides that route and records which of the driver's own trips replaced it.
  ///
  /// [myTripId] must already exist on the server — firestore.rules reads it
  /// to check the driver owns it and that it starts and ends in the same
  /// places. So this is only called after a confirmed create, never after one
  /// that is still queued on the phone.
  Future<bool> claimUnverified({
    required String unverifiedTripId,
    required String myTripId,
    required String myUid,
  }) => commitWrite(
    _trips.doc(unverifiedTripId).update(<String, dynamic>{
      'active': false,
      'claimedBy': myUid,
      'claimedByTripId': myTripId,
      'updatedAt': FieldValue.serverTimestamp(),
    }),
  );

  /// Pauses or resumes a listing. Used by the driver who owns it and, under
  /// a separate rule, by an admin hiding somebody else's.
  Future<bool> setActive(String tripId, bool active) {
    return commitWrite(
      _trips.doc(tripId).update(<String, dynamic>{
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }
}
