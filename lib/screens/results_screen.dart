import 'dart:async';

import 'package:flutter/material.dart';

import '../data/timetables.dart';
import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../models/trip.dart';
import '../services/trip_repository.dart';
import '../state.dart';
import '../ui/errors.dart';
import '../widgets/trip_card.dart';
import 'common.dart';
import 'journey_screen.dart';
import 'trains_screen.dart';
import 'traveller/add_route_screen.dart';
import 'trip_detail_screen.dart';

enum _Order { leave, arrive, changes }

/// Every way from one place to another: the city timetable first, then what
/// people have added.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({
    super.key,
    required this.from,
    required this.to,
    this.when,
    this.city,
  });
  final String from, to;
  final DateTime? when;
  final String? city;
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late String _from = widget.from, _to = widget.to;
  late final String _city = widget.city ?? gt.city;
  Network? _net;
  Spot? _a, _b;
  List<Departure> _direct = <Departure>[];
  List<Journey> _ways = <Journey>[];
  (int, int)? _firstLast;
  bool _loading = true;
  int _shown = 6;
  Kind? _only;
  _Order _order = _Order.leave;
  Future<({List<Trip> same, List<Trip> similar})>? _people;

  bool get _today {
    final DateTime? w = widget.when;
    return w == null || dateOnly(w) == dateOnly(DateTime.now());
  }

  DateTime get _day => dateOnly(widget.when ?? DateTime.now());

  @override
  void initState() {
    super.initState();
    _find();
  }

  void _find() {
    final Future<({List<Trip> same, List<Trip> similar})> p = TripRepository
        .instance
        .search(_from, _to, day: _day, savedOnly: settings.lowData);
    setState(() {
      _loading = true;
      _shown = 6;
      _only = null;
      _people = p;
    });
    unawaited(_timetable());
  }

  Future<void> _timetable() async {
    try {
      if (_city.isNotEmpty) {
        final Network n = await Timetables.instance.network(_city);
        // Let the page appear before the heavy part.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        _net = n;
        _a = n.named(_from);
        _b = n.named(_to);
        final Spot? a = _a, b = _b;
        final int t = nowMinutes(widget.when);
        if (a != null && b != null && a != b) {
          _direct = n.direct(a, b, _day, t);
          _firstLast = n.firstLast(a, b, _day);
          _ways = n.plan(a, b, _day, t);
        } else {
          _direct = <Departure>[];
          _ways = <Journey>[];
          _firstLast = null;
        }
      }
    } catch (_) {
      // Shown as "no timetable" below.
    }
    if (mounted) setState(() => _loading = false);
  }

  void _swap() {
    final String x = _from;
    _from = _to;
    _to = x;
    _find();
  }

  Route2 get _route => Route2(_from, _to, _city);
  String get _nameA => _a == null ? _from : spotName(_a!);
  String get _nameB => _b == null ? _to : spotName(_b!);

  void _share() {
    final StringBuffer t = StringBuffer(fromTo(_nameA, _nameB))..write('\n');
    for (final Departure d in _direct.take(5)) {
      t.write(
        '\n${clock(d.dep)} · ${d.pattern.line.title} · ${duration(d.arr - d.dep)}',
      );
    }
    if (_direct.isEmpty) {
      for (final Journey j in _ways.take(3)) {
        t.write(
          '\n${clock(j.dep)} – ${clock(j.arr)} · ${changesText(j.changes)}',
        );
      }
    }
    t.write('\n\nGaadiTime · Ibtidaa Tech\n${appInfo.playUrl}');
    unawaited(shareText('$t'));
  }

  Future<void> _add() async {
    final bool added = await AddRouteScreen.open(
      context,
      fromPlace: _from,
      toPlace: _to,
    );
    if (added && mounted) _find();
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    final List<Kind> kinds = <Kind>[
      for (final Kind k in Kind.values)
        if (_direct.any((Departure d) => d.pattern.pack.kind == k) ||
            _ways.any((Journey j) => _has(j, k)))
          k,
    ];
    final List<Departure> direct = <Departure>[
      for (final Departure d in _direct)
        if (_only == null || d.pattern.pack.kind == _only) d,
    ];
    final List<Journey> ways = <Journey>[
      for (final Journey j in _ways)
        if (j.changes > 0 &&
            (_only == null ||
                j.legs.every(
                  (Leg l) =>
                      l.ride == null || l.ride!.pattern.pack.kind == _only,
                )))
          j,
    ];
    if (_order == _Order.arrive)
      direct.sort((Departure a, Departure b) => a.arr - b.arr);
    ways.sort(
      (Journey a, Journey b) => switch (_order) {
        _Order.leave => a.dep - b.dep,
        _Order.arrive => a.arr - b.arr,
        _Order.changes =>
          a.changes != b.changes ? a.changes - b.changes : a.arr - b.arr,
      },
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Timings', 'समय', 'وقت')),
        actions: <Widget>[
          ListenableBuilder(
            listenable: gt,
            builder: (BuildContext context, _) {
              final bool on = gt.favourites.contains(_route);
              return IconButton(
                key: const Key('favourite'),
                tooltip: tr(
                  'Save this route',
                  'यह रूट सेव करें',
                  'یہ روٹ محفوظ کریں',
                ),
                icon: Icon(on ? Icons.star : Icons.star_border),
                onPressed: () {
                  tick();
                  gt.toggleRoute(_route);
                },
              );
            },
          ),
          IconButton(
            tooltip: tr('Share', 'शेयर करें', 'شیئر کریں'),
            icon: const Icon(Icons.share_outlined),
            onPressed: _loading ? null : _share,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    fromTo(_nameA, _nameB),
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.swap,
                  icon: const Icon(Icons.swap_vert),
                  onPressed: _swap,
                ),
              ],
            ),
            Note(
              widget.when == null
                  ? tr('Leaving now', 'अभी निकलना है', 'ابھی نکلنا ہے')
                  : '${day3(widget.when!)}, ${fmtDate(widget.when!)} · ${clock(nowMinutes(widget.when))}',
            ),
            if (_loading)
              Busy(
                text: tr(
                  'Finding the best way',
                  'सबसे अच्छा रास्ता खोज रहे हैं',
                  'سب سے اچھا راستہ تلاش کر رہے ہیں',
                ),
              ),
            if (!_loading &&
                (_direct.isNotEmpty || _ways.isNotEmpty)) ...<Widget>[
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    if (kinds.length > 1)
                      for (final Kind k in kinds)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: FilterChip(
                            avatar: Icon(kindIcon(k), size: 18),
                            label: Text(kindName(k)),
                            selected: _only == k,
                            onSelected: (bool v) =>
                                setState(() => _only = v ? k : null),
                          ),
                        ),
                    PopupMenuButton<_Order>(
                      initialValue: _order,
                      onSelected: (_Order o) => setState(() => _order = o),
                      itemBuilder: (_) => <PopupMenuEntry<_Order>>[
                        for (final _Order o in _Order.values)
                          PopupMenuItem<_Order>(
                            value: o,
                            child: Text(_orderName(o)),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(Icons.sort, size: 20),
                            const SizedBox(width: 6),
                            Text(
                              _orderName(_order),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (direct.isNotEmpty) ...<Widget>[
                SectionTitle(tr('Direct', 'सीधी', 'سیدھی')),
                for (final Departure d in direct.take(_shown))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: DepartureCard(
                      net: _net!,
                      ride: d,
                      day: _day,
                      live: _today,
                      from: _nameA,
                      to: _nameB,
                    ),
                  ),
                if (direct.length > _shown)
                  TextButton(
                    onPressed: () => setState(() => _shown += 12),
                    child: Text(
                      tr(
                        'Show later ones',
                        'बाद की भी दिखाएँ',
                        'بعد کی بھی دکھائیں',
                      ),
                    ),
                  ),
                if (_firstLast != null)
                  Note(
                    tr(
                      'First ${clock(_firstLast!.$1)}, last ${clock(_firstLast!.$2)}',
                      'पहली ${clock(_firstLast!.$1)}, आखिरी ${clock(_firstLast!.$2)}',
                      'پہلی ${clock(_firstLast!.$1)}، آخری ${clock(_firstLast!.$2)}',
                    ),
                    icon: Icons.schedule,
                  ),
              ],
              if (ways.isNotEmpty) ...<Widget>[
                SectionTitle(tr('With a change', 'बदलकर', 'بدل کر')),
                for (final Journey j in ways)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: JourneyCard(
                      net: _net!,
                      journey: j,
                      day: _day,
                      live: _today,
                      from: _nameA,
                      to: _nameB,
                    ),
                  ),
              ],
              const SizedBox(height: 10),
              PackCredit(<Pack>{
                for (final Departure d in direct.take(_shown)) d.pattern.pack,
                for (final Journey j in ways)
                  for (final Leg l in j.legs)
                    if (l.ride != null) l.ride!.pattern.pack,
              }),
            ],
            if (!_loading &&
                _net != null &&
                _a != null &&
                _b != null &&
                _direct.isEmpty &&
                _ways.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Note(
                  _firstLast == null
                      ? tr(
                          'Nothing in the timetable for the rest of this day.',
                          'इस दिन के लिए टाइमटेबल में अब कुछ नहीं है।',
                          'اس دن کے لیے ٹائم ٹیبل میں اب کچھ نہیں ہے۔',
                        )
                      : tr(
                          'The last one has gone. The first one leaves at ${clock(_firstLast!.$1)}.',
                          'आखिरी निकल चुकी है। पहली ${clock(_firstLast!.$1)} पर निकलती है।',
                          'آخری نکل چکی ہے۔ پہلی ${clock(_firstLast!.$1)} پر نکلتی ہے۔',
                        ),
                  icon: Icons.nightlight_outlined,
                ),
              ),
            ..._peoplePart(s),
            if (!_loading && (_a == null || _b == null)) ...<Widget>[
              const SizedBox(height: 14),
              Panel(
                onTap: () => push(context, const TrainsScreen()),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.train),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(
                          'Going far? See long-distance trains',
                          'दूर जाना है? लंबी दूरी की ट्रेनें देखें',
                          'دور جانا ہے؟ لمبی دوری کی ٹرینیں دیکھیں',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static bool _has(Journey j, Kind k) =>
      j.legs.any((Leg l) => l.ride?.pattern.pack.kind == k);

  static String _orderName(_Order o) => switch (o) {
    _Order.leave => tr('Leaves first', 'पहले निकले', 'پہلے نکلے'),
    _Order.arrive => tr('Arrives first', 'पहले पहुँचे', 'پہلے پہنچے'),
    _Order.changes => tr('Fewest changes', 'कम बदलना पड़े', 'کم بدلنا پڑے'),
  };

  List<Widget> _peoplePart(S s) => <Widget>[
    SectionTitle(tr('Added by people', 'लोगों ने जोड़ा', 'لوگوں نے جوڑا')),
    FutureBuilder<({List<Trip> same, List<Trip> similar})>(
      future: _people,
      builder:
          (
            BuildContext context,
            AsyncSnapshot<({List<Trip> same, List<Trip> similar})> snap,
          ) {
            if (snap.connectionState != ConnectionState.done)
              return const Busy();
            Widget card(Trip t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TripCard(
                trip: t,
                fromIndex: t.indexOfPlace(_from),
                onTap: () => push(
                  context,
                  TripDetailScreen(trip: t, fromIndex: t.indexOfPlace(_from)),
                ),
              ),
            );
            final List<Trip> same = snap.data?.same ?? <Trip>[],
                similar = snap.data?.similar ?? <Trip>[];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (snap.hasError)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Note(
                      friendlyError(s, snap.error!),
                      icon: Icons.wifi_off,
                    ),
                  ),
                for (final Trip t in same) card(t),
                if (similar.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Note(
                      tr(
                        'Similar names. Check that it is the place you mean.',
                        'मिलते-जुलते नाम। देख लें कि यह वही जगह है।',
                        'ملتے جلتے نام۔ دیکھ لیں کہ یہ وہی جگہ ہے۔',
                      ),
                    ),
                  ),
                  for (final Trip t in similar) card(t),
                ],
                if (!snap.hasError && same.isEmpty && similar.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Note('${s.noResults} ${s.noResultsAddPrompt}'),
                  ),
                OutlinedButton.icon(
                  key: const Key('add-route'),
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(s.addRoute),
                ),
              ],
            );
          },
    ),
  ];
}

String changesText(int n) => switch (n) {
  0 => tr('no change', 'बिना बदले', 'بغیر بدلے'),
  1 => tr('1 change', '1 बार बदलें', '1 بار بدلیں'),
  _ => tr('$n changes', '$n बार बदलें', '$n بار بدلیں'),
};

const TextStyle _time = TextStyle(
  fontSize: 20,
  height: 1.2,
  fontWeight: FontWeight.w800,
  fontFeatures: kTabular,
);

/// One vehicle that goes all the way.
class DepartureCard extends StatelessWidget {
  const DepartureCard({
    super.key,
    required this.net,
    required this.ride,
    required this.day,
    required this.live,
    required this.from,
    required this.to,
  });
  final Network net;
  final Departure ride;
  final DateTime day;
  final bool live;
  final String from, to;
  @override
  Widget build(BuildContext context) {
    final num? fare = net.fareOf(ride);
    final Brand b = Brand.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => push(
        context,
        JourneyScreen(
          net: net,
          journey: Journey(<Leg>[Leg.ride(ride)], fare),
          day: day,
          from: from,
          to: to,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(clock(ride.dep), style: _time),
                    if (live)
                      Ticking(
                        builder: (_, DateTime now) =>
                            Countdown(ride.dep - nowMinutes(now)),
                      ),
                  ],
                ),
              ),
              if (fare != null)
                Text(
                  rupees(fare),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Flexible(child: LineChip(ride.pattern)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr(
                    'towards ${headName(net, ride.pattern)}',
                    '${headName(net, ride.pattern)} की ओर',
                    '${headName(net, ride.pattern)} کی طرف',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: b.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Note(
            <String>[
              tr(
                'Reaches ${clock(ride.arr)}',
                '${clock(ride.arr)} पर पहुँचेगी',
                '${clock(ride.arr)} پر پہنچے گی',
              ),
              duration(ride.arr - ride.dep),
              if (ride.gap > 0) everyText((ride.gap / 60).round()),
            ].join(' · '),
          ),
        ],
      ),
    );
  }
}

String everyText(int min) =>
    tr('about every $min min', 'लगभग हर $min मिनट', 'تقریباً ہر $min منٹ');

/// A way that needs a change.
class JourneyCard extends StatelessWidget {
  const JourneyCard({
    super.key,
    required this.net,
    required this.journey,
    required this.day,
    required this.live,
    required this.from,
    required this.to,
  });
  final Network net;
  final Journey journey;
  final DateTime day;
  final bool live;
  final String from, to;
  @override
  Widget build(BuildContext context) {
    final int walk = journey.legs.fold(0, (int n, Leg l) => n + l.walk);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => push(
        context,
        JourneyScreen(net: net, journey: journey, day: day, from: from, to: to),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      fromTo(clock(journey.dep), clock(journey.arr)),
                      style: _time,
                    ),
                    if (live)
                      Ticking(
                        builder: (_, DateTime now) =>
                            Countdown(journey.dep - nowMinutes(now)),
                      ),
                  ],
                ),
              ),
              if (journey.fare != null)
                Text(
                  rupees(journey.fare!),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final Leg l in journey.legs)
                if (l.ride != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 170),
                    child: LineChip(l.ride!.pattern),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.directions_walk,
                        size: 16,
                        color: Brand.of(context).muted,
                      ),
                      Text(
                        '${l.walk}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Brand.of(context).muted,
                        ),
                      ),
                    ],
                  ),
            ],
          ),
          const SizedBox(height: 4),
          Note(
            <String>[
              duration(journey.minutes),
              changesText(journey.changes),
              if (walk > 0)
                tr('$walk min walk', '$walk मिनट पैदल', '$walk منٹ پیدل'),
            ].join(' · '),
          ),
        ],
      ),
    );
  }
}
