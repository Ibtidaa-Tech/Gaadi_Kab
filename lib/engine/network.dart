/// All timetables of one city as a single network: next departures, routes with
/// changes, first and last service, and stops nearby. Pure Dart.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'pack.dart';
import 'sound.dart';

/// Metres between two points; plenty accurate inside a city.
double metres(double aLat, double aLon, double bLat, double bLon) {
  final double k = math.cos((aLat + bLat) * math.pi / 360);
  final double x = (bLon - aLon) * k, y = bLat - aLat;
  return math.sqrt(x * x + y * y) * 111320;
}

/// Minutes to walk [m] metres through real streets.
int walkMinutes(double m) => math.max(1, (m * 1.3 / 75).ceil());

/// One place on the map with every stop that carries its name, for example
/// Andheri with its local train, metro and bus stops.
class Spot {
  Spot(this.name, this.hi, this.ur, this.lat, this.lon, this.stops, this.kinds);
  final String name;
  String hi, ur;
  final double lat, lon;
  final List<int> stops;
  final Set<Kind> kinds;
  late final SoundIndex index = SoundIndex(name);
}

/// A vehicle at a stop: which pattern, and when its trip started.
class Departure {
  const Departure(
    this.pattern,
    this.profile,
    this.start,
    this.board,
    this.alight,
    this.gap,
  );
  final Pattern pattern;
  final int profile, start; // start: minutes after midnight of the chosen day
  final int board, alight; // positions in the pattern; alight -1 = not chosen
  final int gap; // seconds between vehicles, 0 for an exact time

  int at(int position) => start + pattern.profiles[profile][position];
  int get dep => at(board);
  int get arr => at(alight);
  int stopAt(int position) => pattern.base + pattern.stops[position];
}

class Leg {
  const Leg.ride(Departure this.ride)
    : walk = 0,
      fromStop = -1,
      toStop = -1,
      startWalk = 0;
  const Leg.walk(this.fromStop, this.toStop, this.startWalk, this.walk)
    : ride = null;
  final Departure? ride;
  final int fromStop, toStop, startWalk, walk; // walking legs, minutes
  int get dep => ride?.dep ?? startWalk;
  int get arr => ride?.arr ?? startWalk + walk;
}

class Journey {
  Journey(this.legs, this.fare);
  final List<Leg> legs;
  final num? fare;
  int get dep => legs.first.dep;
  int get arr => legs.last.arr;
  int get minutes => arr - dep;
  int get changes => legs.where((Leg l) => l.ride != null).length - 1;
}

class Network {
  Network(this.packs) {
    int n = 0;
    for (final Pack p in packs) {
      for (final Pattern x in p.patterns) {
        x.base = n;
        patterns.add(x);
      }
      for (final PackStop s in p.stops) {
        stops.add(s);
        kinds.add(p.kind);
      }
      n += p.stops.length;
    }
    _serving = List<List<int>>.generate(n, (_) => <int>[], growable: false);
    for (int i = 0; i < patterns.length; i++) {
      final Pattern p = patterns[i];
      for (int k = 0; k < p.stops.length; k++) {
        _serving[p.base + p.stops[k]].add(i << 10 | k);
      }
    }
    for (int i = 0; i < n; i++) {
      (_grid[_cell(stops[i].lat, stops[i].lon)] ??= <int>[]).add(i);
    }
    _group();
  }

  final List<Pack> packs;
  final List<Pattern> patterns = <Pattern>[];
  final List<PackStop> stops = <PackStop>[];
  final List<Kind> kinds = <Kind>[];
  final List<Spot> spots = <Spot>[];
  late final Int32List spotOf;
  late final List<List<int>> _serving; // pattern number << 10 | position
  final Map<int, List<int>> _grid = <int, List<int>>{};
  final Map<int, List<(int, int)>> _walks = <int, List<(int, int)>>{};

  static const double _step = .005; // about 550 m
  static int _cell(double lat, double lon) =>
      (lat / _step).floor() * 100000 + (lon / _step).floor();

  /// Stops within [m] metres, nearest first.
  List<(int stop, double metres)> around(double lat, double lon, double m) {
    final List<(int, double)> out = <(int, double)>[];
    final int r = (m / 480).ceil();
    for (int y = -r; y <= r; y++) {
      for (int x = -r; x <= r; x++) {
        for (final int s
            in _grid[_cell(lat + y * _step, lon + x * _step)] ??
                const <int>[]) {
          final double d = metres(lat, lon, stops[s].lat, stops[s].lon);
          if (d <= m) out.add((s, d));
        }
      }
    }
    return out
      ..sort(((int, double) a, (int, double) b) => a.$2.compareTo(b.$2));
  }

  static final RegExp _extra = RegExp(
    r'\b(metro station|railway station|metro|rly stn|station|stn|bus stand|bus stop|bus station|bus depot)\b',
    caseSensitive: false,
  );

  void _group() {
    spotOf = Int32List(stops.length)..fillRange(0, stops.length, -1);
    final Map<String, List<int>> bySound = <String, List<int>>{};
    // Trains and metros first, so their plain names win over bus stop names.
    final List<int> order = List<int>.generate(stops.length, (int i) => i)
      ..sort((int a, int b) {
        const Map<Kind, int> rank = <Kind, int>{
          Kind.train: 0,
          Kind.metro: 1,
          Kind.bus: 2,
        };
        final int d = rank[kinds[a]]! - rank[kinds[b]]!;
        return d != 0 ? d : a - b;
      });
    for (final int i in order) {
      final PackStop s = stops[i];
      final String plain = s.name
          .replaceAll(RegExp(r'\s*\(.*?\)'), '')
          .replaceAll(_extra, '')
          .trim();
      final String key = soundOf(plain.isEmpty ? s.name : plain);
      final List<int> same = bySound[key] ??= <int>[];
      int found = -1;
      for (final int k in same) {
        if (metres(s.lat, s.lon, spots[k].lat, spots[k].lon) < 1200) {
          found = k;
          break;
        }
      }
      if (found < 0) {
        found = spots.length;
        same.add(found);
        spots.add(Spot(s.name, s.hi, s.ur, s.lat, s.lon, <int>[], <Kind>{}));
      }
      final Spot spot = spots[found];
      spot.stops.add(i);
      spot.kinds.add(kinds[i]);
      if (spot.hi.isEmpty) spot.hi = s.hi;
      if (spot.ur.isEmpty) spot.ur = s.ur;
      spotOf[i] = found;
    }
  }

  // ---------------------------------------------------------------- times

  int _dayKey = 0;
  final Map<Pattern, List<(int, Run?, Every?)>> _today =
      <Pattern, List<(int, Run?, Every?)>>{};

  /// Every group of trips of [p] that runs on [day], with the minutes to add:
  /// -1440 for yesterday's trips that are still running after midnight.
  List<(int shift, Run?, Every?)> _active(Pattern p, DateTime day) {
    final int key = ymd(day);
    if (key != _dayKey) {
      _dayKey = key;
      _today.clear();
    }
    return _today[p] ??= _find(p, day);
  }

  static List<(int, Run?, Every?)> _find(Pattern p, DateTime day) {
    final DateTime before = DateTime(day.year, day.month, day.day - 1);
    final Pack k = p.pack;
    bool on(int s, DateTime d) => k.services[s].runs(d, k.from, k.to);
    return <(int, Run?, Every?)>[
      for (final Run r in p.runs) ...<(int, Run?, Every?)>[
        if (on(r.service, day)) (0, r, null),
        if (r.starts.last + p.profiles[r.profile].last >= 1440 &&
            on(r.service, before))
          (-1440, r, null),
      ],
      for (final Every e in p.every) ...<(int, Run?, Every?)>[
        if (on(e.service, day)) (0, null, e),
        if (e.last + p.profiles[e.profile].last >= 1440 &&
            on(e.service, before))
          (-1440, null, e),
      ],
    ];
  }

  static int _firstAtOrAfter(Int32List a, int t) {
    int lo = 0, hi = a.length;
    while (lo < hi) {
      final int m = (lo + hi) >> 1;
      if (a[m] < t) {
        lo = m + 1;
      } else {
        hi = m;
      }
    }
    return lo;
  }

  /// The next vehicle of [p] leaving position [at] at or after minute [t].
  Departure? _next(Pattern p, int at, int t, DateTime day) {
    int best = 1 << 30, start = 0, profile = 0, gap = 0;
    for (final (int shift, Run? r, Every? e) in _active(p, day)) {
      if (r != null) {
        final int off = p.profiles[r.profile][at];
        final int i = _firstAtOrAfter(r.starts, t - off - shift);
        if (i == r.starts.length) continue;
        final int s = r.starts[i] + shift;
        if (s + off < best) {
          best = s + off;
          start = s;
          profile = r.profile;
          gap = 0;
        }
      } else if (e != null) {
        final int off = p.profiles[e.profile][at];
        final double wait = (t - off - shift - e.first) * 60 / e.gap;
        final int n = wait <= 0 ? 0 : wait.ceil();
        final int s = (e.first + n * e.gap / 60).ceil();
        if (s > e.last) continue;
        if (s + shift + off < best) {
          best = s + shift + off;
          start = s + shift;
          profile = e.profile;
          gap = e.gap;
        }
      }
    }
    return best == 1 << 30 ? null : Departure(p, profile, start, at, -1, gap);
  }

  /// The next vehicle of one line in one direction from one of its stops.
  Departure? nextOn(Pattern p, int at, int t, DateTime day) =>
      _next(p, at, t, day);

  /// The last vehicle of [p] leaving [at] from [notBefore] on and reaching [to] by [by].
  Departure? _latest(
    Pattern p,
    int at,
    int to,
    int by,
    int notBefore,
    DateTime day,
  ) {
    Departure? best;
    for (final (int shift, Run? r, Every? e) in _active(p, day)) {
      Departure? d;
      if (r != null) {
        final int i =
            _firstAtOrAfter(
              r.starts,
              by - p.profiles[r.profile][to] - shift + 1,
            ) -
            1;
        if (i >= 0) d = Departure(p, r.profile, r.starts[i] + shift, at, to, 0);
      } else if (e != null) {
        final int latest = math.min(
          e.last,
          by - p.profiles[e.profile][to] - shift,
        );
        if (latest >= e.first) {
          final int s =
              (e.first + ((latest - e.first) * 60 ~/ e.gap) * e.gap / 60)
                  .floor();
          d = Departure(p, e.profile, s + shift, at, to, e.gap);
        }
      }
      if (d != null && d.dep >= notBefore && (best == null || d.dep > best.dep))
        best = d;
    }
    return best;
  }

  /// Vehicles that go straight from one spot to another, soonest first.
  List<Departure> direct(
    Spot from,
    Spot to,
    DateTime day,
    int t, {
    int until = 1440 + 240,
    int limit = 40,
  }) {
    final Set<int> goal = to.stops.toSet();
    final List<Departure> out = <Departure>[];
    _eachDirect(from, goal, (Pattern p, int a, int b) {
      for (final (int shift, Run? r, Every? e) in _active(p, day)) {
        if (r != null) {
          final int off = p.profiles[r.profile][a];
          int n = 0;
          for (
            int i = _firstAtOrAfter(r.starts, t - off - shift);
            i < r.starts.length && n < limit;
            i++, n++
          ) {
            final int s = r.starts[i] + shift;
            if (s + off > until) break;
            out.add(Departure(p, r.profile, s, a, b, 0));
          }
        } else if (e != null) {
          final int off = p.profiles[e.profile][a];
          final int first = math.max(
            0,
            ((t - off - shift - e.first) * 60 / e.gap).ceil(),
          );
          for (int i = first; i < first + 8; i++) {
            final int s = (e.first + i * e.gap / 60).ceil();
            if (s > e.last || s + shift + off > until) break;
            out.add(Departure(p, e.profile, s + shift, a, b, e.gap));
          }
        }
      }
    });
    out.sort(
      (Departure x, Departure y) =>
          x.dep != y.dep ? x.dep - y.dep : x.arr - y.arr,
    );
    // The same vehicle can be listed under two stops of one spot.
    final Set<String> seen = <String>{};
    out.retainWhere(
      (Departure d) =>
          seen.add('${d.pattern.pack.id}|${d.pattern.route}|${d.dep}|${d.arr}'),
    );
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  void _eachDirect(
    Spot from,
    Set<int> goal,
    void Function(Pattern p, int board, int alight) use,
  ) {
    final Map<int, (int, int)> best = <int, (int, int)>{};
    for (final int s in from.stops) {
      for (final int v in _serving[s]) {
        final int n = v >> 10, a = v & 1023;
        final Pattern p = patterns[n];
        for (int b = a + 1; b < p.stops.length; b++) {
          if (!goal.contains(p.base + p.stops[b])) continue;
          final (int, int)? old = best[n];
          // Loops pass a place twice: keep the shortest ride.
          if (old == null || b - a < old.$2 - old.$1) best[n] = (a, b);
          break;
        }
      }
    }
    best.forEach((int n, (int, int) ab) => use(patterns[n], ab.$1, ab.$2));
  }

  /// First and last direct service of [day], as minutes after midnight.
  (int, int)? firstLast(Spot from, Spot to, DateTime day) {
    int? a, b;
    _eachDirect(from, to.stops.toSet(), (Pattern p, int at, _) {
      for (final (int shift, Run? r, Every? e) in _active(p, day)) {
        if (shift != 0) continue;
        final int off = p.profiles[r?.profile ?? e!.profile][at];
        final int x = (r?.starts.first ?? e!.first) + off,
            y = (r?.starts.last ?? e!.last) + off;
        if (a == null || x < a!) a = x;
        if (b == null || y > b!) b = y;
      }
    });
    return a == null ? null : (a!, b!);
  }

  /// What leaves a spot next, one entry per line and direction.
  List<Departure> board(
    Spot spot,
    DateTime day,
    int t, {
    int limit = 30,
    int until = 1440 + 240,
  }) {
    final Map<String, Departure> best = <String, Departure>{};
    for (final int s in spot.stops) {
      for (final int v in _serving[s]) {
        final Pattern p = patterns[v >> 10];
        final int at = v & 1023;
        if (at == p.stops.length - 1) continue; // it ends here
        final Departure? d = _next(p, at, t, day);
        if (d == null || d.dep > until) continue;
        final String key = '${p.pack.id}|${p.line.title}|${endName(p)}';
        final Departure? old = best[key];
        if (old == null || d.dep < old.dep) best[key] = d;
      }
    }
    final List<Departure> out = best.values.toList()
      ..sort((Departure a, Departure b) => a.dep - b.dep);
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  /// Several departures of one line from one spot (tapping a row of [board]).
  List<int> more(Departure d, DateTime day, int t, {int count = 6}) {
    final List<int> out = <int>[];
    int at = t;
    while (out.length < count) {
      final Departure? n = _next(d.pattern, d.board, at, day);
      if (n == null) break;
      out.add(n.dep);
      at = n.dep + 1;
    }
    return out;
  }

  String endName(Pattern p) =>
      p.head.isNotEmpty ? p.head : stops[p.base + p.stops.last].name;

  // ---------------------------------------------------------------- routes

  List<(int, int)> _walksFrom(int s) => _walks[s] ??= <(int, int)>[
    for (final (int o, double d) in around(stops[s].lat, stops[s].lon, 500))
      if (o != s && (d <= 200 || kinds[s] != Kind.bus || kinds[o] != Kind.bus))
        (o, walkMinutes(d)),
  ];

  /// Best ways from one spot to another leaving at or after [t], with at most
  /// [rides] vehicles. Fewer changes come first when times are equal.
  List<Journey> plan(
    Spot from,
    Spot to,
    DateTime day,
    int t, {
    int rides = 3,
    int options = 4,
  }) {
    final List<Journey> out = <Journey>[];
    int start = t;
    for (int i = 0; i < options; i++) {
      final List<Journey> found = _search(from, to, day, start, rides);
      if (found.isEmpty) break;
      out.addAll(found);
      start = found.map((Journey j) => j.dep).reduce(math.min) + 1;
      if (start > 1440 + 180) break;
    }
    // A change is a bother: it has to save about eight minutes to be worth showing.
    int cost(Journey j) => j.arr + j.changes * 8;
    final List<Journey> best = <Journey>[];
    for (int i = 0; i < out.length; i++) {
      final Journey j = out[i];
      bool beaten = false;
      for (int k = 0; k < out.length && !beaten; k++) {
        final Journey o = out[k];
        if (k == i || o.dep < j.dep || o.changes > j.changes) continue;
        beaten =
            cost(o) < cost(j) ||
            (cost(o) == cost(j) && (o.dep > j.dep || k < i));
      }
      if (!beaten) best.add(j);
    }
    best.sort(
      (Journey a, Journey b) =>
          cost(a) != cost(b) ? cost(a) - cost(b) : b.dep - a.dep,
    );
    return best.length > options + 1 ? best.sublist(0, options + 1) : best;
  }

  List<Journey> _search(Spot from, Spot to, DateTime day, int t, int rides) {
    const int never = 1 << 30;
    final int n = stops.length;
    final Int32List best = Int32List(n)..fillRange(0, n, never);
    // Per round: how each stop was reached.
    final List<Map<int, Leg>> came = <Map<int, Leg>>[];
    final List<Map<int, Leg>> footFrom = <Map<int, Leg>>[];
    Map<int, int> marked = <int, int>{}; // stop -> minute ready to board
    for (final int s in from.stops) {
      best[s] = t;
      marked[s] = t;
    }
    final Map<int, Leg> walkFirst = <int, Leg>{};
    for (final int s in from.stops) {
      for (final (int o, int w) in _walksFrom(s)) {
        if (t + w < best[o]) {
          best[o] = t + w;
          marked[o] = t + w;
          walkFirst[o] = Leg.walk(s, o, t, w);
        }
      }
    }
    final Set<int> goal = to.stops.toSet();
    final Map<int, int> goalWalk = <int, int>{for (final int g in goal) g: 0};
    for (final int g in goal) {
      for (final (int o, int w) in _walksFrom(g)) {
        if (!goal.contains(o) && w < (goalWalk[o] ?? never)) goalWalk[o] = w;
      }
    }
    int bestArrival = never;
    final List<Journey> out = <Journey>[];
    for (int round = 0; round < rides && marked.isNotEmpty; round++) {
      final Map<int, int> queue =
          <int, int>{}; // pattern -> first position worth boarding
      marked.forEach((int s, _) {
        for (final int v in _serving[s]) {
          final int p = v >> 10, at = v & 1023;
          final int? old = queue[p];
          if (old == null || at < old) queue[p] = at;
        }
      });
      final Map<int, Leg> reached = <int, Leg>{};
      queue.forEach((int pn, int first) {
        final Pattern p = patterns[pn];
        Departure? on;
        for (int i = first; i < p.stops.length; i++) {
          final int s = p.base + p.stops[i];
          if (on != null) {
            final int a = on.at(i);
            if (a < best[s] && a < bestArrival) {
              best[s] = a;
              reached[s] = Leg.ride(
                Departure(p, on.profile, on.start, on.board, i, on.gap),
              );
            }
          }
          final int? ready = marked[s];
          if (ready == null) continue;
          if (on == null || ready <= on.at(i)) {
            final Departure? d = _next(p, i, ready, day);
            if (d != null && (on == null || d.dep < on.at(i))) on = d;
          }
        }
      });
      came.add(reached);
      // Walk on from every stop reached, then get ready to board again.
      marked = <int, int>{};
      final Map<int, Leg> onFoot = <int, Leg>{};
      reached.forEach((int s, Leg l) {
        marked[s] = l.arr + 1; // a minute to change at the same stop
        for (final (int o, int w) in _walksFrom(s)) {
          final int a = l.arr + w;
          if (a < best[o] && a < bestArrival) {
            best[o] = a;
            marked[o] = a + 1;
            onFoot[o] = Leg.walk(s, o, l.arr, w);
          }
        }
      });
      // The best arrival with this number of vehicles.
      int end = -1, arrival = bestArrival, walk = 0;
      goalWalk.forEach((int s, int w) {
        final Leg? l = reached[s];
        if (l != null && l.arr + w < arrival) {
          arrival = l.arr + w;
          end = s;
          walk = w;
        }
      });
      if (end >= 0) {
        bestArrival = arrival;
        final Journey? j = _trace(
          came,
          footFrom,
          walkFirst,
          end,
          round,
          walk,
          goal,
          day,
        );
        if (j != null) out.add(j);
      }
      footFrom.add(onFoot);
    }
    return out;
  }

  Journey? _trace(
    List<Map<int, Leg>> came,
    List<Map<int, Leg>> foot,
    Map<int, Leg> walkFirst,
    int end,
    int round,
    int lastWalk,
    Set<int> goal,
    DateTime day,
  ) {
    final List<Leg> legs = <Leg>[];
    int s = end;
    for (int r = round; r >= 0; r--) {
      final Leg? l = came[r][s];
      if (l == null) return null;
      legs.insert(0, l);
      s = l.ride!.stopAt(l.ride!.board);
      if (r == 0) break;
      final Leg? w = foot[r - 1][s];
      if (w != null && !_better(came[r - 1][s], w)) {
        legs.insert(0, w);
        s = w.fromStop;
      }
    }
    final Leg? w = walkFirst[s];
    if (w != null) legs.insert(0, w);
    // Leave home as late as possible: move each earlier vehicle to the last
    // one that still makes the next connection.
    for (int i = legs.length - 2; i >= 0; i--) {
      final Leg l = legs[i], next = legs[i + 1];
      if (l.ride == null) {
        legs[i] = Leg.walk(
          l.fromStop,
          l.toStop,
          next.dep - l.walk - (i == 0 ? 0 : 1),
          l.walk,
        );
        continue;
      }
      final Departure d = l.ride!;
      final int by = next.ride == null ? next.dep : next.dep - 1;
      final Departure? later = _latest(
        d.pattern,
        d.board,
        d.alight,
        by,
        d.dep,
        day,
      );
      if (later != null) legs[i] = Leg.ride(later);
      if (next.ride == null)
        legs[i + 1] = Leg.walk(
          next.fromStop,
          next.toStop,
          legs[i].arr,
          next.walk,
        );
    }
    if (lastWalk > 0) {
      int near = goal.first;
      double d = double.infinity;
      for (final int g in goal) {
        final double m = metres(
          stops[end].lat,
          stops[end].lon,
          stops[g].lat,
          stops[g].lon,
        );
        if (m < d) {
          d = m;
          near = g;
        }
      }
      legs.add(Leg.walk(end, near, legs.last.arr, lastWalk));
    }
    return Journey(legs, _fare(legs));
  }

  static bool _better(Leg? a, Leg b) => a != null && a.arr <= b.arr;

  /// Total fare when every vehicle's fare is known. Changing lines inside one
  /// metro is a single ticket.
  num? _fare(List<Leg> legs) {
    num total = 0;
    int i = 0;
    final List<Departure> rides = <Departure>[
      for (final Leg l in legs)
        if (l.ride != null) l.ride!,
    ];
    while (i < rides.length) {
      int k = i;
      while (k + 1 < rides.length &&
          rides[k + 1].pattern.pack == rides[i].pattern.pack) {
        k++;
      }
      final num? f = rides[i].pattern.pack.fare(
        rides[i].pattern.stops[rides[i].board],
        rides[k].pattern.stops[rides[k].alight],
      );
      if (f == null ||
          rides.sublist(i, k + 1).any((Departure d) => !d.pattern.line.fares))
        return null;
      total += f;
      i = k + 1;
    }
    return total;
  }

  num? fareOf(Departure d) => d.pattern.line.fares
      ? d.pattern.pack.fare(d.pattern.stops[d.board], d.pattern.stops[d.alight])
      : null;
}

/// Finding a spot by the name somebody typed or said, in any script.
extension Finding on Network {
  List<Spot> find(String text, {int limit = 12}) {
    final SoundQuery q = SoundQuery(text);
    final List<(int, Spot)> out = <(int, Spot)>[];
    int top = 0;
    for (final Spot s in spots) {
      final int score = s.index.score(q);
      if (score == 0 || score * 2 < top) continue;
      if (score > top) top = score;
      final int rail =
          s.kinds.contains(Kind.train) || s.kinds.contains(Kind.metro) ? 12 : 0;
      out.add((score * 4 + rail + math.min(10, s.stops.length), s));
    }
    if (top <= 45) {
      // Nothing that fits well: perhaps a spelling mistake.
      out.clear();
      top = 0;
      for (final Spot s in spots) {
        final int score = q.near(s.name, s.index);
        if (score == 0) continue;
        if (score > top) top = score;
        out.add((score * 4 + math.min(10, s.stops.length), s));
      }
    }
    out.sort(
      ((int, Spot) a, (int, Spot) b) =>
          a.$1 != b.$1 ? b.$1 - a.$1 : a.$2.name.length - b.$2.name.length,
    );
    // With a real match at the top, names that only sound a bit alike go.
    return <Spot>[
      for (final (int n, Spot s) in out.take(limit))
        if (n >= top * 2) s,
    ];
  }

  /// The spot that is this place, or null when the city has none by that name.
  Spot? named(String name) {
    for (final Spot s in find(name, limit: 5)) {
      if (s.name == name ||
          s.hi == name ||
          s.ur == name ||
          samePlace(s.name, name))
        return s;
    }
    // "Panvel" is a fair reading of "Panvel Station" or "Panvel Bus Depot".
    final String sound = soundOf(name);
    for (final Spot s in find(name, limit: 5)) {
      if (sound.length >= 4 && s.index.sound.startsWith('$sound ')) return s;
    }
    return null;
  }

  /// Spots within [m] metres, nearest first.
  List<(Spot, int)> spotsNear(
    double lat,
    double lon, {
    double m = 1500,
    int limit = 25,
  }) {
    final Map<int, int> best = <int, int>{};
    for (final (int s, double d) in around(lat, lon, m)) {
      best.putIfAbsent(spotOf[s], () => d.round());
    }
    return <(Spot, int)>[
      for (final MapEntry<int, int> e in best.entries.take(limit))
        (spots[e.key], e.value),
    ];
  }

  /// Every line of one pack with its patterns, busiest direction first.
  Map<PackRoute, List<Pattern>> linesOf(Pack pack) {
    final Map<PackRoute, List<Pattern>> out = <PackRoute, List<Pattern>>{};
    for (final Pattern p in pack.patterns) {
      (out[p.line] ??= <Pattern>[]).add(p);
    }
    for (final List<Pattern> l in out.values) {
      l.sort((Pattern a, Pattern b) => b.weight - a.weight);
    }
    return out;
  }
}
