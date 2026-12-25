import 'dart:async';

import 'package:flutter/material.dart';

import '../data/timetables.dart';
import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../state.dart';
import 'common.dart';
import 'line_screen.dart';

/// What leaves a stop or station next.
class StopScreen extends StatefulWidget {
  const StopScreen({super.key, required this.name, required this.city});
  final String name, city;
  @override
  State<StopScreen> createState() => _StopScreenState();
}

class _StopScreenState extends State<StopScreen> {
  Network? _net;
  Spot? _spot;
  bool _ready = false;
  Kind? _only;

  @override
  void initState() {
    super.initState();
    unawaited(
      Timetables.instance
          .network(widget.city)
          .then(
            (Network n) {
              if (!mounted) return;
              setState(() {
                _net = n;
                _spot = n.named(widget.name);
                _ready = true;
              });
            },
            onError: (_) {
              if (mounted) setState(() => _ready = true);
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Spot? spot = _spot;
    final SavedStop me = SavedStop(widget.name, widget.city);
    return ToolPage(
      title: spot == null ? widget.name : spotName(spot),
      actions: <Widget>[
        ListenableBuilder(
          listenable: gt,
          builder: (_, _) => IconButton(
            tooltip: tr(
              'Save this stop',
              'यह स्टॉप सेव करें',
              'یہ اسٹاپ محفوظ کریں',
            ),
            icon: Icon(gt.stops.contains(me) ? Icons.star : Icons.star_border),
            onPressed: () {
              tick();
              gt.toggleStop(me);
            },
          ),
        ),
      ],
      child: !_ready
          ? const Busy()
          : spot == null
          ? Note(
              tr(
                'This stop is not in the timetable any more.',
                'यह स्टॉप अब टाइमटेबल में नहीं है।',
                'یہ اسٹاپ اب ٹائم ٹیبل میں نہیں ہے۔',
              ),
            )
          : Ticking(
              builder: (BuildContext context, DateTime now) {
                final int m = nowMinutes(now);
                final List<Departure> all = _net!.board(
                  spot,
                  now,
                  m,
                  limit: 60,
                );
                final List<Departure> list = <Departure>[
                  for (final Departure d in all)
                    if (_only == null || d.pattern.pack.kind == _only) d,
                ];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (spot.kinds.length > 1)
                      Wrap(
                        spacing: 8,
                        children: <Widget>[
                          for (final Kind k in Kind.values)
                            if (spot.kinds.contains(k))
                              FilterChip(
                                avatar: Icon(kindIcon(k), size: 18),
                                label: Text(kindName(k)),
                                selected: _only == k,
                                onSelected: (bool v) =>
                                    setState(() => _only = v ? k : null),
                              ),
                        ],
                      ),
                    if (spot.kinds.length > 1) const SizedBox(height: 6),
                    if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Note(
                          tr(
                            'Nothing more today.',
                            'आज अब कुछ नहीं है।',
                            'آج اب کچھ نہیں ہے۔',
                          ),
                          icon: Icons.nightlight_outlined,
                        ),
                      ),
                    for (final Departure d in list)
                      BoardRow(net: _net!, ride: d, now: m, day: now),
                    const SizedBox(height: 16),
                    PackCredit(<Pack>{
                      for (final Departure d in list) d.pattern.pack,
                    }),
                  ],
                );
              },
            ),
    );
  }
}

class BoardRow extends StatelessWidget {
  const BoardRow({
    super.key,
    required this.net,
    required this.ride,
    required this.now,
    required this.day,
  });
  final Network net;
  final Departure ride;
  final int now;
  final DateTime day;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => push(context, LineScreen(net: net, ride: ride, day: day)),
    child: Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Brand.of(context).line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[Flexible(child: LineChip(ride.pattern))],
                ),
                const SizedBox(height: 4),
                Text(
                  headName(net, ride.pattern),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                clock(ride.dep),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: kTabular,
                ),
              ),
              Countdown(ride.dep - now),
            ],
          ),
        ],
      ),
    ),
  );
}
