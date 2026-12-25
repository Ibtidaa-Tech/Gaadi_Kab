/// The city timetables: which cities there are, and loading one of them.
///
/// Every pack is inside the app, so all of this works without internet. When
/// there is internet, newer packs are fetched from the project's own page, so
/// a changed timetable does not need a new version of the app.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../engine/inflate.dart';
import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/store.dart';
import '../l10n/strings.dart';
import '../native.dart';

const List<String> kPackHosts = <String>[
  'https://cdn.jsdelivr.net/gh/Ibtidaa-Tech/Gaadi_Kab@main/data',
  'https://raw.githubusercontent.com/Ibtidaa-Tech/Gaadi_Kab/main/data',
];

class City {
  const City(
    this.id,
    this.en,
    this.hi,
    this.ur,
    this.state,
    this.lat,
    this.lon,
  );
  factory City.from(Map<String, dynamic> j) => City(
    j['id'] as String,
    j['en'] as String,
    j['hi'] as String,
    j['ur'] as String,
    j['state'] as String,
    (j['lat'] as num).toDouble(),
    (j['lon'] as num).toDouble(),
  );
  final String id, en, hi, ur, state;
  final double lat, lon;
  String get name => tr(en, hi, ur);
}

class PackInfo {
  const PackInfo(
    this.id,
    this.city,
    this.kind,
    this.version,
    this.to,
    this.credit,
    this.licence,
    this.licenceUrl,
  );
  factory PackInfo.from(Map<String, dynamic> j) => PackInfo(
    j['id'] as String,
    j['city'] as String,
    kindFrom(j['kind'] as String?),
    j['version'] as int,
    j['to'] as int,
    j['credit'] as String,
    j['licence'] as String,
    j['licenceUrl'] as String,
  );
  final String id, city, credit, licence, licenceUrl;
  final Kind kind;
  final int version, to;
}

class _Manifest {
  _Manifest(String text) {
    final Map<String, dynamic> j = jsonDecode(text) as Map<String, dynamic>;
    if (j['v'] != 1) throw const FormatException('Newer format');
    for (final dynamic c in j['cities'] as List<dynamic>) {
      final City x = City.from(c as Map<String, dynamic>);
      cities[x.id] = x;
    }
    for (final dynamic p in j['packs'] as List<dynamic>) {
      final PackInfo x = PackInfo.from(p as Map<String, dynamic>);
      packs[x.id] = x;
    }
  }
  final Map<String, City> cities = <String, City>{};
  final Map<String, PackInfo> packs = <String, PackInfo>{};
}

/// Runs away from the screen, so nothing stutters.
Network _build(List<Uint8List> files) {
  final Network n = Network(<Pack>[
    for (final Uint8List f in files)
      Pack.fromJson(jsonDecode(utf8.decode(gunzip(f))) as Map<String, dynamic>),
  ]);
  for (final Spot s in n.spots) {
    s.index; // prepared here once, for searching while typing
  }
  return n;
}

class Timetables extends ChangeNotifier {
  Timetables._();
  static final Timetables instance = Timetables._();

  late _Manifest _bundled;
  _Manifest? _fetched;
  final Map<String, Future<Network>> _open = <String, Future<Network>>{};

  Map<String, City> get _all => <String, City>{
    ..._bundled.cities,
    ...?_fetched?.cities,
  };
  List<City> get cities =>
      _all.values.toList()..sort((City a, City b) => a.en.compareTo(b.en));
  City? city(String id) => _all[id];

  List<PackInfo> packsOf(String city) => <PackInfo>[
    for (final PackInfo p in <String, PackInfo>{
      ..._bundled.packs,
      ...?_fetched?.packs,
    }.values)
      if (p.city == city) p,
  ];
  Set<Kind> kindsOf(String city) => <Kind>{
    for (final PackInfo p in packsOf(city)) p.kind,
  };

  Future<void> init() async {
    _bundled = _Manifest(
      await rootBundle.loadString('assets/packs/manifest.json'),
    );
    final File? f = await _file('manifest.json');
    try {
      if (f != null && f.existsSync())
        _fetched = _Manifest(f.readAsStringSync());
    } catch (_) {
      // A half-written file: the packs inside the app still work.
    }
  }

  static Future<File?> _file(String name) async {
    final String? dir = await Native.folder();
    return dir == null ? null : File('$dir/packs/$name');
  }

  /// The network of a city. The last two cities stay ready.
  Future<Network> network(String city) {
    final Future<Network>? ready = _open.remove(city);
    final Future<Network> n = ready ?? _load(city);
    _open[city] = n;
    while (_open.length > 2) {
      _open.remove(_open.keys.first);
    }
    return n;
  }

  Future<Network> _load(String city) async {
    try {
      final List<Uint8List> files = <Uint8List>[];
      for (final PackInfo p in packsOf(city)) {
        final Uint8List? b = await _bytes(p);
        if (b != null) files.add(b);
      }
      return await compute(_build, files);
    } catch (_) {
      unawaited(Future<void>.microtask(() => _open.remove(city)));
      rethrow;
    }
  }

  Future<Uint8List?> _bytes(PackInfo p) async {
    final PackInfo? inside = _bundled.packs[p.id];
    if (inside == null || p.version > inside.version) {
      final File? f = await _file('${p.id}-${p.version}.json.gz');
      if (f != null && f.existsSync()) return f.readAsBytesSync();
      if (inside == null) return _download(p);
    }
    final ByteData d = await rootBundle.load('assets/packs/${p.id}.json.gz');
    return d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes);
  }

  static Future<http.Response?> _get(String path) async {
    for (final String h in kPackHosts) {
      try {
        final http.Response r = await http
            .get(Uri.parse('$h/$path'))
            .timeout(const Duration(seconds: 20));
        if (r.statusCode == 200) return r;
      } catch (_) {
        // Try the next address.
      }
    }
    return null;
  }

  Future<Uint8List?> _download(PackInfo p) async {
    final http.Response? r = await _get('packs/${p.id}.json.gz');
    if (r == null) return null;
    try {
      Pack.fromJson(
        jsonDecode(utf8.decode(gunzip(r.bodyBytes))) as Map<String, dynamic>,
      );
      final File? f = await _file('${p.id}-${p.version}.json.gz');
      if (f != null) {
        f.parent.createSync(recursive: true);
        for (final FileSystemEntity old in f.parent.listSync()) {
          if (old.path.contains('/${p.id}-')) old.deleteSync();
        }
        f.writeAsBytesSync(r.bodyBytes, flush: true);
      }
      return r.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  /// Looks for newer timetables once a day, and fetches those of [city].
  Future<void> refresh(String city) async {
    if (kIsWeb || settings.lowData) return;
    final int today = ymd(DateTime.now());
    if (Store.integer('cache.packs') == today) return;
    final http.Response? r = await _get('manifest.json');
    if (r == null) return;
    try {
      final _Manifest m = _Manifest(r.body);
      final File? f = await _file('manifest.json');
      if (f == null) return;
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(r.body, flush: true);
      _fetched = m;
      Store.put('cache.packs', today);
      bool fresh = false;
      for (final PackInfo p in m.packs.values) {
        if (p.city != city || p.version <= (_bundled.packs[p.id]?.version ?? 0))
          continue;
        final File? have = await _file('${p.id}-${p.version}.json.gz');
        if (have != null && have.existsSync()) continue;
        fresh = await _download(p) != null || fresh;
      }
      if (fresh) _open.remove(city);
      notifyListeners();
    } catch (_) {
      // Keep what we have.
    }
  }

  /// The closest city with a timetable, within about 60 km.
  City? nearest(double lat, double lon) {
    City? best;
    double d = 60000;
    for (final City c in _all.values) {
      final double x = metres(lat, lon, c.lat, c.lon);
      if (x < d) {
        d = x;
        best = c;
      }
    }
    return best;
  }
}
