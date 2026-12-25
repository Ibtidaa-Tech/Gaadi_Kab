import 'dart:async';

import 'package:flutter/material.dart';

import '../data/timetables.dart';
import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../state.dart';
import 'common.dart';
import 'line_screen.dart';

/// Every line of a city, then every stop of a line.
class TimetablesScreen extends StatefulWidget {
  const TimetablesScreen({super.key});
  @override
  State<TimetablesScreen> createState() => _TimetablesScreenState();
}

class _TimetablesScreenState extends State<TimetablesScreen> {
  late String _city = gt.city.isNotEmpty
      ? gt.city
      : Timetables.instance.cities.first.id;
  Network? _net;
  int _pack = 0;
  String _q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final String c = _city;
    unawaited(
      Timetables.instance.network(c).then((Network n) {
        if (mounted && c == _city) setState(() => _net = n);
      }, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Network? n = _net;
    final List<Pack> packs = n?.packs ?? <Pack>[];
    final Pack? pack = packs.isEmpty
        ? null
        : packs[_pack.clamp(0, packs.length - 1)];
    final String q = _q.trim().toLowerCase();
    final List<MapEntry<PackRoute, List<Pattern>>> lines = pack == null
        ? <MapEntry<PackRoute, List<Pattern>>>[]
        : <MapEntry<PackRoute, List<Pattern>>>[
            for (final MapEntry<PackRoute, List<Pattern>> e
                in n!.linesOf(pack).entries)
              if (q.isEmpty ||
                  '${e.key.title} ${e.key.long}'.toLowerCase().contains(q))
                e,
          ];
    lines.sort(
      (
        MapEntry<PackRoute, List<Pattern>> a,
        MapEntry<PackRoute, List<Pattern>> b,
      ) => _natural(a.key.title, b.key.title),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('All timetables', 'सभी टाइमटेबल', 'تمام ٹائم ٹیبل')),
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    DropdownButtonFormField<String>(
                      initialValue: _city,
                      isExpanded: true,
                      menuMaxHeight: 420,
                      decoration: InputDecoration(
                        labelText: tr('City', 'शहर', 'شہر'),
                      ),
                      items: <DropdownMenuItem<String>>[
                        for (final City c in Timetables.instance.cities)
                          DropdownMenuItem<String>(
                            value: c.id,
                            child: Text(c.name),
                          ),
                      ],
                      onChanged: (String? v) {
                        setState(() {
                          _city = v!;
                          _net = null;
                          _pack = 0;
                        });
                        _load();
                      },
                    ),
                    if (packs.length > 1) ...<Widget>[
                      const SizedBox(height: 12),
                      Pick<int>(
                        value: _pack,
                        options: <int, String>{
                          for (int i = 0; i < packs.length; i++)
                            i: kindName(packs[i].kind),
                        },
                        onChanged: (int v) => setState(() => _pack = v),
                      ),
                    ],
                    if (pack != null && pack.routes.length > 12) ...<Widget>[
                      const SizedBox(height: 12),
                      TextField(
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: tr(
                            'Bus number or place',
                            'बस नंबर या जगह',
                            'بس نمبر یا جگہ',
                          ),
                        ),
                        onChanged: (String v) => setState(() => _q = v),
                      ),
                    ],
                    if (n == null) const Busy(),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: lines.length,
                itemBuilder: (BuildContext context, int i) {
                  final Pattern p = lines[i].value.first;
                  return InkWell(
                    onTap: () => push(
                      context,
                      LineTimesScreen(net: n, patterns: lines[i].value),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Brand.of(context).line),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: <Widget>[
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: LineChip(p),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              fromTo(
                                stopName(n!.stops[p.base + p.stops.first]),
                                stopName(n.stops[p.base + p.stops.last]),
                              ),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            if (pack != null)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverToBoxAdapter(child: PackCredit(<Pack>[pack])),
              ),
          ],
        ),
      ),
    );
  }

  /// "9" before "10", and names in order.
  static int _natural(String a, String b) {
    final int? x = int.tryParse(RegExp(r'^\d+').stringMatch(a) ?? ''),
        y = int.tryParse(RegExp(r'^\d+').stringMatch(b) ?? '');
    if (x != null && y != null && x != y) return x - y;
    if ((x == null) != (y == null)) return x == null ? 1 : -1;
    return a.compareTo(b);
  }
}

/// One line: choose the direction, see first, last and the next from each stop.
class LineTimesScreen extends StatefulWidget {
  const LineTimesScreen({super.key, required this.net, required this.patterns});
  final Network net;
  final List<Pattern> patterns;
  @override
  State<LineTimesScreen> createState() => _LineTimesScreenState();
}

class _LineTimesScreenState extends State<LineTimesScreen> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final Network n = widget.net;
    // One entry per pair of ends: the one with the most trips.
    final Map<(int, int), Pattern> ends = <(int, int), Pattern>{};
    for (final Pattern p in widget.patterns) {
      ends.putIfAbsent((p.stops.first, p.stops.last), () => p);
    }
    final List<Pattern> all = ends.values.take(40).toList();
    final Pattern p = all[_i];
    final DateTime now = DateTime.now();
    final int m = nowMinutes(now);
    String way(Pattern p) => fromTo(
      stopName(n.stops[p.base + p.stops.first]),
      stopName(n.stops[p.base + p.stops.last]),
    );
    return ToolPage(
      title: p.line.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (all.length > 1)
            DropdownButtonFormField<int>(
              initialValue: _i,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: tr('Direction', 'किस ओर', 'کس طرف'),
              ),
              items: <DropdownMenuItem<int>>[
                for (int i = 0; i < all.length; i++)
                  DropdownMenuItem<int>(
                    value: i,
                    child: Text(
                      way(all[i]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (int? v) => setState(() => _i = v!),
            )
          else
            Text(
              way(p),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          const SizedBox(height: 6),
          if (p.line.agency.isNotEmpty) Note(p.line.agency),
          SectionTitle(
            tr('Next from each stop', 'हर स्टॉप से अगली', 'ہر اسٹاپ سے اگلی'),
          ),
          for (int i = 0; i < p.stops.length - 1; i++)
            Builder(
              builder: (BuildContext context) {
                final Departure? d = n.nextOn(p, i, m, now);
                return InkWell(
                  onTap: d == null
                      ? null
                      : () => push(
                          context,
                          LineScreen(net: n, ride: d, day: now),
                        ),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Brand.of(context).line),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: lineColor(p.line, context),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            stopName(n.stops[p.base + p.stops[i]]),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          d == null
                              ? tr('No more today', 'आज और नहीं', 'آج اور نہیں')
                              : clock(d.dep),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabular,
                            color: d == null ? Brand.of(context).muted : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: <Widget>[
                Icon(Icons.circle, size: 8, color: lineColor(p.line, context)),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    stopName(n.stops[p.base + p.stops.last]),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          PackCredit(<Pack>[p.pack]),
        ],
      ),
    );
  }
}
