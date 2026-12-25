import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/india_places.dart';
import '../engine/sound.dart';
import '../kit/store.dart';
import '../logic/place_key.dart';
import '../models/area.dart';
import '../models/place_suggestion.dart';
import '../models/trip.dart';

/// Place suggestions and the `places` collection.
///
/// `places/{name|state|district}` holds every place used in a trip, with its
/// district. Written when a trip is saved; read by sound while someone types.
///
/// Cost: a suggestion query reads at most [remoteLimit] documents. Queries
/// wait 300 ms after the last keystroke, need 2+ letters, and results are
/// cached for the session.
class PlaceRepository {
  PlaceRepository._();
  static final PlaceRepository instance = PlaceRepository._();

  static const int remoteLimit = 12;
  static const int schemaVersion = 1;

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _places =>
      _db.collection('places');

  final Map<String, List<PlaceSuggestion>> _cache = {};
  int _seq = 0;

  /// Suggestions for what the person has typed so far, in any script.
  Future<List<PlaceSuggestion>> suggest(String text) async {
    final q = SoundQuery(text);
    if (q.sound.isEmpty || text.trim().length < 2) return const [];
    final builtIn = IndiaPlaces.instance.match(q);
    if (settings.lowData) return builtIn;
    final mySeq = ++_seq;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (mySeq != _seq) return builtIn; // a newer keystroke replaced this one
    List<PlaceSuggestion> posted;
    try {
      posted = await _postedFor(q);
    } catch (_) {
      posted = const []; // offline or not allowed: built-in list only
    }
    return mergeSuggestions(posted, builtIn);
  }

  Future<List<PlaceSuggestion>> _postedFor(SoundQuery q) async {
    final key = q.bones;
    if (key.length < 2) return const [];
    final cached = _cache[key];
    final list = cached ?? (_cache[key] = await _fetch(key));
    return [
      for (final p in list)
        if (SoundIndex(p.name).score(q) > 0) p,
    ];
  }

  Future<List<PlaceSuggestion>> _fetch(String key) async {
    final snap = await _places
        .where('bones', isGreaterThanOrEqualTo: key)
        .where('bones', isLessThan: '$key~')
        .orderBy('bones')
        .limit(remoteLimit)
        .get();
    return [
      for (final doc in snap.docs)
        PlaceSuggestion(
          name: (doc.data()['name'] as String?) ?? '',
          area: Area(
            state: (doc.data()['state'] as String?) ?? '',
            district: (doc.data()['district'] as String?) ?? '',
          ),
          posted: true,
        ),
    ].where((s) => s.name.isNotEmpty).toList();
  }

  /// Records the stops of a saved trip so they appear as suggestions.
  /// One small write per stop. Failures are ignored: the trip itself is
  /// already saved, and a missing suggestion is harmless.
  Future<void> recordStops(List<Stop> stops) async {
    await Future.wait([
      for (final st in stops)
        if (st.key.isNotEmpty) _recordOne(st),
    ]);
    _cache.clear(); // so the driver sees the new places right away
  }

  Future<void> _recordOne(Stop st) async {
    final id =
        '${placeKey(st.place)}|${placeKey(st.area.state)}|${placeKey(st.area.district)}';
    try {
      await _places.doc(id).set(<String, dynamic>{
        'name': st.place.trim(),
        'key': placeKey(st.place),
        'bones': st.key,
        'state': st.area.state.trim(),
        'district': st.area.district.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
        'v': schemaVersion,
      });
    } catch (_) {
      // Ignored on purpose, see recordStops.
    }
  }
}
