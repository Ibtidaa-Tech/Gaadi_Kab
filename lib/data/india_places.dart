import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../engine/sound.dart';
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
      places.add(_Place(name, (r[1] as num).toInt()));
    }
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
  final List<_Place> _places;

  int indexOfState(String name) {
    final k = placeKey(name);
    return states.indexWhere((s) => placeKey(s) == k);
  }

  /// District names of one state, sorted.
  List<String> districtsOf(int stateIndex) => [
    for (final d in _districts)
      if (d.stateIndex == stateIndex) d.name,
  ];

  /// Towns and districts that sound like what was typed, best first.
  List<PlaceSuggestion> match(SoundQuery q, {int limit = 6}) {
    if (q.sound.isEmpty) return const [];
    final found = <(int, _Place)>[];
    var top = 0;
    for (final p in _places) {
      final score = p.index.score(q);
      if (score > 0) found.add((score, p));
      if (score > top) top = score;
    }
    if (top <= 45) {
      // Nothing that fits well: perhaps a spelling mistake.
      found.clear();
      for (final p in _places) {
        final score = q.near(p.name, p.index);
        if (score > 0) found.add((score, p));
      }
    }
    found.sort((a, b) {
      if (a.$1 != b.$1) return b.$1 - a.$1;
      final d = a.$2.name.length - b.$2.name.length;
      return d != 0 ? d : a.$2.name.compareTo(b.$2.name);
    });
    return [
      for (final (score, p) in found.take(limit))
        if (score * 2 >= found.first.$1) _suggestion(p),
    ];
  }

  PlaceSuggestion _suggestion(_Place p) {
    final d = _districts[p.districtIndex];
    return PlaceSuggestion(
      name: p.name,
      area: Area(state: states[d.stateIndex], district: d.name),
      posted: false,
    );
  }
}

class _District {
  const _District(this.name, this.stateIndex);
  final String name;
  final int stateIndex;
}

class _Place {
  _Place(this.name, this.districtIndex);
  late final SoundIndex index = SoundIndex(name);
  final String name;
  final int districtIndex;
}
