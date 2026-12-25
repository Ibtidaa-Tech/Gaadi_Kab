import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../data/timetables.dart';
import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../state.dart';
import 'common.dart';
import 'place_search_screen.dart';
import 'stop_screen.dart';

/// Stops around the person and what leaves them next.
class NearbyTab extends StatefulWidget {
  const NearbyTab({super.key});
  @override
  State<NearbyTab> createState() => _NearbyTabState();
}

class _NearbyTabState extends State<NearbyTab> {
  static Position? _at; // kept while the person looks at other tabs
  bool _busy = false, _refused = false;
  Network? _net;
  String _city = '';
  List<(Spot, int)> _spots = <(Spot, int)>[];

  @override
  void initState() {
    super.initState();
    // Only looks on its own when the person has allowed it before.
    unawaited(_look(ask: false));
  }

  Future<void> _look({required bool ask}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final Position? p = await locate(ask: ask) ?? _at;
    if (!mounted) return;
    if (p == null) {
      setState(() {
        _busy = false;
        _refused = ask;
      });
      return;
    }
    _at = p;
    final City? c = Timetables.instance.nearest(p.latitude, p.longitude);
    try {
      final Network? n = c == null
          ? null
          : await Timetables.instance.network(c.id);
      if (!mounted) return;
      setState(() {
        _net = n;
        _city = c?.id ?? '';
        _spots = n?.spotsNear(p.latitude, p.longitude) ?? <(Spot, int)>[];
        if (_spots.isEmpty && n != null)
          _spots = n.spotsNear(p.latitude, p.longitude, m: 5000, limit: 10);
        _busy = false;
      });
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _search() async {
    if (gt.city.isEmpty) {
      toast(
        context,
        tr(
          'First choose a city on the Search page.',
          'पहले खोज वाले पेज पर शहर चुनें।',
          'پہلے تلاش والے صفحے پر شہر چنیں۔',
        ),
      );
      return;
    }
    final String? name = await PlaceSearchScreen.open(
      context,
      tr('Find a stop', 'स्टॉप खोजें', 'اسٹاپ تلاش کریں'),
      stopsOnly: true,
    );
    if (name != null && mounted)
      push(context, StopScreen(name: name, city: gt.city));
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => _look(ask: true),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: <Widget>[
        Text(
          tr('Near you', 'आपके पास', 'آپ کے پاس'),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _search,
          icon: const Icon(Icons.search),
          label: Text(
            tr(
              'Find a stop or station',
              'स्टॉप या स्टेशन खोजें',
              'اسٹاپ یا اسٹیشن تلاش کریں',
            ),
          ),
        ),
        if (_busy) const Busy(),
        if (!_busy && _at == null) ...<Widget>[
          const SizedBox(height: 18),
          Note(
            _refused
                ? tr(
                    'Location is off or not allowed. Turn it on in your phone settings, or find a stop by name.',
                    'लोकेशन बंद है या अनुमति नहीं है। फ़ोन की सेटिंग में चालू करें, या नाम से स्टॉप खोजें।',
                    'لوکیشن بند ہے یا اجازت نہیں ہے۔ فون کی سیٹنگ میں چالو کریں، یا نام سے اسٹاپ تلاش کریں۔',
                  )
                : tr(
                    'With your location, this page lists the stops around you and what leaves next. Your location stays on this phone.',
                    'लोकेशन से यहाँ आपके आस-पास के स्टॉप और अगली गाड़ियाँ दिखेंगी। आपकी लोकेशन इसी फ़ोन में रहती है।',
                    'لوکیشن سے یہاں آپ کے آس پاس کے اسٹاپ اور اگلی گاڑیاں دکھیں گی۔ آپ کی لوکیشن اسی فون میں رہتی ہے۔',
                  ),
            icon: Icons.lock_outline,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () => _look(ask: true),
            icon: const Icon(Icons.my_location),
            label: Text(
              tr('Use my location', 'मेरी लोकेशन लें', 'میری لوکیشن لیں'),
            ),
          ),
        ],
        if (!_busy && _at != null && _spots.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Note(
              tr(
                'No stops with an open timetable near you yet. On the Search page, choose your district to see what people have added.',
                'आपके पास अभी खुले टाइमटेबल वाला कोई स्टॉप नहीं है। खोज वाले पेज पर अपना ज़िला चुनें और लोगों के जोड़े रूट देखें।',
                'آپ کے پاس ابھی کھلے ٹائم ٹیبل والا کوئی اسٹاپ نہیں ہے۔ تلاش والے صفحے پر اپنا ضلع چنیں اور لوگوں کے جوڑے روٹ دیکھیں۔',
              ),
              icon: Icons.info_outline,
            ),
          ),
        if (_net != null && _spots.isNotEmpty)
          Ticking(
            seconds: 30,
            builder: (BuildContext context, DateTime now) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const SizedBox(height: 14),
                for (final (Spot s, int m) in _spots.take(15)) ...<Widget>[
                  _card(context, s, m, now),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
      ],
    ),
  );

  Widget _card(BuildContext context, Spot s, int m, DateTime now) {
    final int t = nowMinutes(now);
    // The next of each kind first, so buses do not crowd out the train.
    final List<Departure> board = _net!.board(s, now, t, limit: 80);
    final List<Departure> next = <Departure>[
      for (final Kind k in Kind.values)
        ?board.where((Departure d) => d.pattern.pack.kind == k).firstOrNull,
    ];
    for (final Departure d in board) {
      if (next.length >= 3) break;
      if (!next.contains(d)) next.add(d);
    }
    next.sort((Departure a, Departure b) => a.dep - b.dep);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => push(context, StopScreen(name: s.name, city: _city)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              for (final Kind k in Kind.values)
                if (s.kinds.contains(k))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Icon(kindIcon(k), size: 18),
                  ),
              Expanded(
                child: Text(
                  spotName(s),
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                m < 1000
                    ? tr('$m m', '$m मी', '$m میٹر')
                    : tr(
                        '${(m / 1000).toStringAsFixed(1)} km',
                        '${(m / 1000).toStringAsFixed(1)} किमी',
                        '${(m / 1000).toStringAsFixed(1)} کلومیٹر',
                      ),
                style: TextStyle(color: Brand.of(context).muted),
              ),
            ],
          ),
          if (next.isEmpty)
            Note(
              tr(
                'Nothing more today.',
                'आज अब कुछ नहीं है।',
                'آج اب کچھ نہیں ہے۔',
              ),
            ),
          for (final Departure d in next)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: <Widget>[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: LineChip(d.pattern),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      headName(_net!, d.pattern),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Countdown(d.dep - t),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
