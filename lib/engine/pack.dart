/// One timetable pack (see tools/build_packs.py for the file format).
///
/// Pure Dart. Times are minutes after midnight and may pass 1440 for services
/// that run on after midnight.
library;

import 'dart:typed_data';

enum Kind { metro, train, bus }

Kind kindFrom(String? s) => switch (s) {
  'metro' => Kind.metro,
  'train' => Kind.train,
  _ => Kind.bus,
};

/// 20261225 for 25 December 2026.
int ymd(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

class PackStop {
  const PackStop(this.name, this.hi, this.ur, this.lat, this.lon);
  final String name, hi, ur;
  final double lat, lon;
}

class PackRoute {
  const PackRoute(
    this.short,
    this.long,
    this.color,
    this.agency, {
    this.fares = true,
  });
  final String short, long, color, agency;

  /// False when this line charges more than the fares in the pack (AC locals).
  final bool fares;

  /// What people call it: "Blue Line", "210", "Western line".
  String get title =>
      long.isEmpty ||
          (short.isNotEmpty &&
              RegExp(r'\d').hasMatch(short) &&
              !RegExp('[Ll]ine').hasMatch(long))
      ? (short.isEmpty ? long : short)
      : long;
}

class Service {
  const Service(this.mask, this.from, this.to, this.extra, this.off);
  final int mask, from, to;
  final Set<int> extra, off;

  /// [packFrom] and [packTo] are the dates of the whole timetable. After they
  /// pass, the weekday pattern is still the best guess, and the app says so.
  bool runs(DateTime day, int packFrom, int packTo) {
    final int d = ymd(day);
    if (extra.contains(d)) return true;
    if (off.contains(d)) return false;
    if (d < from && from != packFrom) return false;
    if (d > to && to != packTo) return false;
    return mask & (1 << (day.weekday - 1)) != 0;
  }
}

/// Trips with exact starting times.
class Run {
  const Run(this.service, this.profile, this.starts);
  final int service, profile;
  final Int32List starts;
}

/// Trips that come every so many seconds between two times.
class Every {
  const Every(this.service, this.profile, this.first, this.last, this.gap);
  final int service, profile, first, last, gap;
}

/// One route in one direction with one list of stops.
class Pattern {
  Pattern(
    this.pack,
    this.route,
    this.head,
    this.stops,
    this.profiles,
    this.runs,
    this.every,
  );
  final Pack pack;
  final int route;
  final String head;
  final Int32List stops; // numbers within the pack
  final List<Int32List> profiles;
  final List<Run> runs;
  final List<Every> every;

  /// Where this pack's stops start in the network's list.
  int base = 0;
  PackRoute get line => pack.routes[route];

  /// Roughly how many trips a day it makes.
  int get weight {
    int n = 0;
    for (final Run r in runs) {
      n += r.starts.length;
    }
    for (final Every e in every) {
      n += (e.last - e.first) * 60 ~/ e.gap + 1;
    }
    return n;
  }
}

class Pack {
  Pack({
    required this.id,
    required this.city,
    required this.kind,
    required this.credit,
    required this.licence,
    required this.licenceUrl,
    required this.from,
    required this.to,
    required this.services,
    required this.routes,
    required this.stops,
    required this.prices,
    required this.matrix,
  });

  final String id, city, credit, licence, licenceUrl, matrix;
  final Kind kind;
  final int from, to;
  final List<Service> services;
  final List<PackRoute> routes;
  final List<PackStop> stops;
  final List<num> prices;
  late final List<Pattern> patterns;

  bool expired(DateTime day) => ymd(day) > to;

  factory Pack.fromJson(Map<String, dynamic> j) {
    if (j['v'] != 1)
      throw const FormatException(
        'This timetable needs a newer version of the app',
      );
    final List<dynamic> agencies = j['agencies'] as List<dynamic>;
    Set<int> ints(dynamic l) => (l as List<dynamic>).cast<int>().toSet();
    Int32List list(dynamic l) =>
        Int32List.fromList((l as List<dynamic>).cast<int>());
    final Map<String, dynamic>? fares = j['fares'] as Map<String, dynamic>?;
    final Pack p = Pack(
      id: j['id'] as String,
      city: j['city'] as String,
      kind: kindFrom(j['kind'] as String?),
      credit: j['credit'] as String,
      licence: j['licence'] as String,
      licenceUrl: j['licenceUrl'] as String,
      from: j['from'] as int,
      to: j['to'] as int,
      services: <Service>[
        for (final dynamic s in j['services'] as List<dynamic>)
          Service(
            (s as List<dynamic>)[0] as int,
            s[1] as int,
            s[2] as int,
            ints(s[3]),
            ints(s[4]),
          ),
      ],
      routes: <PackRoute>[
        for (final dynamic r in j['routes'] as List<dynamic>)
          PackRoute(
            (r as List<dynamic>)[0] as String,
            r[1] as String,
            r[2] as String,
            (r[3] as int) < agencies.length
                ? agencies[r[3] as int] as String
                : '',
            fares: r.length < 5 || r[4] == 1,
          ),
      ],
      stops: <PackStop>[
        for (final dynamic s in j['stops'] as List<dynamic>)
          PackStop(
            (s as List<dynamic>)[0] as String,
            s[1] as String,
            s[2] as String,
            (s[3] as int) / 1e5,
            (s[4] as int) / 1e5,
          ),
      ],
      prices: fares == null
          ? const <num>[]
          : (fares['prices'] as List<dynamic>).cast<num>(),
      matrix: fares == null ? '' : fares['matrix'] as String,
    );
    p.patterns = <Pattern>[
      for (final dynamic x in j['patterns'] as List<dynamic>)
        Pattern(
          p,
          (x as List<dynamic>)[0] as int,
          x[1] as String,
          list(x[2]),
          <Int32List>[for (final dynamic o in x[3] as List<dynamic>) list(o)],
          <Run>[
            for (final dynamic r in x[4] as List<dynamic>)
              Run(
                (r as List<dynamic>)[0] as int,
                r[1] as int,
                _sum(list(r[2])),
              ),
          ],
          <Every>[
            for (final dynamic e in x[5] as List<dynamic>)
              Every(
                (e as List<dynamic>)[0] as int,
                e[1] as int,
                e[2] as int,
                e[3] as int,
                e[4] as int,
              ),
          ],
        ),
    ];
    return p;
  }

  /// Starting times are stored as the gap from the one before.
  static Int32List _sum(Int32List gaps) {
    for (int i = 1; i < gaps.length; i++) {
      gaps[i] += gaps[i - 1];
    }
    return gaps;
  }

  static const String _letters =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

  /// Adult single fare between two stops of this pack, or null if not known.
  num? fare(int a, int b) {
    if (matrix.isEmpty || a == b) return null;
    final int i = _letters.indexOf(matrix[a * stops.length + b]);
    return i < 0 || i >= prices.length ? null : prices[i];
  }
}
