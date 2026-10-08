import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../logic/place_key.dart';
import '../models/area.dart';
import '../models/place_suggestion.dart';

/// Built-in list of Indian states, districts and towns (sub-district HQs),
/// from assets/india_places.json. See tools/build_india_places.py for the
/// source (LGD, Govt of India) and how to refresh it.
class IndiaPlaces {
  IndiaPlaces._(this.asOf, this.states, this._districts, this._places);

  /// Empty list, used until [load] finishes or if the asset fails to load.
  IndiaPlaces._empty()
    : asOf = '',
      states = const [],
      _districts = const [],
      _places = const [];

  static const String assetPath = 'assets/india_places.json';

  static IndiaPlaces instance = IndiaPlaces._empty();

  /// Loads the asset once. Safe to call again; never throws (the app still
  /// works without the list, just with fewer suggestions).
  static Future<void> load() async {
    if (instance.states.isNotEmpty) return;
    try {
      instance = IndiaPlaces.fromJson(await rootBundle.loadString(assetPath));
    } catch (_) {
      instance = IndiaPlaces._empty();
    }
  }

  factory IndiaPlaces.fromJson(String source) {
    final data = jsonDecode(source) as Map<String, dynamic>;
    final states = (data['states'] as List<dynamic>).cast<String>();
    final districts = <_District>[];
    for (final row in data['districts'] as List<dynamic>) {
      final r = row as List<dynamic>;
      districts.add(_District(r[0] as String, (r[1] as num).toInt()));
    }
    final places = <_Place>[];
    for (final row in data['places'] as List<dynamic>) {
      final r = row as List<dynamic>;
      final name = r[0] as String;
      places.add(_Place(placeKey(name), name, (r[1] as num).toInt()));
    }
    places.sort((a, b) => a.key.compareTo(b.key));
    return IndiaPlaces._(
      (data['asOf'] as String?) ?? '',
      List<String>.unmodifiable(states),
      List<_District>.unmodifiable(districts),
      List<_Place>.unmodifiable(places),
    );
  }

  final String asOf;

  /// State / UT names, sorted.
  final List<String> states;
  final List<_District> _districts;
  final List<_Place> _places; // sorted by key

  int indexOfState(String name) {
    final k = placeKey(name);
    return states.indexWhere((s) => placeKey(s) == k);
  }

  /// District names of one state, sorted.
  List<String> districtsOf(int stateIndex) => [
    for (final d in _districts)
      if (d.stateIndex == stateIndex) d.name,
  ];

  /// Towns and districts whose name starts with [key] (a placeKey),
  /// at most [limit]. Uses binary search on the sorted list.
  List<PlaceSuggestion> match(String key, {int limit = 6}) {
    if (key.isEmpty || _places.isEmpty) return const [];
    var lo = 0;
    var hi = _places.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_places[mid].key.compareTo(key) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final out = <PlaceSuggestion>[];
    for (var i = lo; i < _places.length && out.length < limit; i++) {
      final p = _places[i];
      if (!p.key.startsWith(key)) break;
      final d = _districts[p.districtIndex];
      out.add(
        PlaceSuggestion(
          name: p.name,
          area: Area(state: states[d.stateIndex], district: d.name),
          posted: false,
        ),
      );
    }
    return out;
  }
}

class _District {
  const _District(this.name, this.stateIndex);
  final String name;
  final int stateIndex;
}

class _Place {
  const _Place(this.key, this.name, this.districtIndex);
  final String key;
  final String name;
  final int districtIndex;
}
