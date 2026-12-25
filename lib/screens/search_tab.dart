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
import '../models/area.dart';
import '../models/trip.dart';
import '../services/trip_repository.dart';
import '../state.dart';
import '../widgets/trip_card.dart';
import 'city_screen.dart';
import 'common.dart';
import 'place_search_screen.dart';
import 'results_screen.dart';
import 'timetables_screen.dart';
import 'trains_screen.dart';
import 'traveller/add_route_screen.dart';
import 'trip_detail_screen.dart';

/// Where to where, your saved routes with their next vehicle, and what people
/// have added in your district.
class SearchTab extends StatefulWidget {
  const SearchTab({super.key});
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  // Kept while the person looks at other tabs.
  static String _from = '', _to = '';
  DateTime? _when;

  Future<void> _pick(bool from, {bool speak = false}) async {
    final S s = S.of(context);
    final String? p = await PlaceSearchScreen.open(
      context,
      from ? s.from : s.to,
      initial: from ? _from : _to,
      speak: speak,
    );
    if (p == null || !mounted) return;
    setState(() => from ? _from = p : _to = p);
    // The usual next step, without another tap.
    if (from && _to.isEmpty) await _pick(false);
  }

  Future<void> _pickWhen() async {
    final DateTime now = DateTime.now();
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _when ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (d == null || !mounted) return;
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when ?? now),
    );
    if (t == null || !mounted) return;
    setState(() => _when = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  void _go(String from, String to) {
    if (from.isEmpty || to.isEmpty) {
      toast(
        context,
        tr('Choose both places.', 'दोनों जगहें चुनें।', 'دونوں جگہیں چنیں۔'),
      );
      return;
    }
    if (from == to) {
      toast(
        context,
        tr(
          'Both places are the same.',
          'दोनों जगहें एक ही हैं।',
          'دونوں جگہیں ایک ہی ہیں۔',
        ),
      );
      return;
    }
    tick();
    gt.searched(Route2(from, to, gt.city));
    push(context, ResultsScreen(from: from, to: to, when: _when));
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    final Brand b = Brand.of(context);
    Widget field(bool from) {
      final String v = from ? _from : _to;
      return InkWell(
        key: Key(from ? 'pick-from' : 'pick-to'),
        onTap: () => _pick(from),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
          child: Row(
            children: <Widget>[
              Icon(
                from ? Icons.trip_origin : Icons.place,
                size: 20,
                color: from ? b.muted : b.accentText,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      from ? s.from : s.to,
                      style: TextStyle(fontSize: 13, color: b.muted),
                    ),
                    Text(
                      v.isEmpty ? s.placeHint : v,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: v.isEmpty
                            ? FontWeight.w400
                            : FontWeight.w700,
                        color: v.isEmpty ? b.muted : null,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr(
                  'Say the place',
                  'जगह का नाम बोलें',
                  'جگہ کا نام بولیں',
                ),
                icon: const Icon(Icons.mic_none),
                onPressed: () => _pick(from, speak: true),
              ),
            ],
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: gt,
      builder: (BuildContext context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: InkWell(
              key: const Key('pick-city'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => push(context, const CityScreen()),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        placeTitle(),
                        style: const TextStyle(
                          fontSize: 24,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Icon(Icons.expand_more, size: 28),
                  ],
                ),
              ),
            ),
          ),
          Note(_have()),
          const SizedBox(height: 14),
          Panel(
            padding: EdgeInsets.zero,
            child: Stack(
              alignment: AlignmentDirectional.centerEnd,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    field(true),
                    const Divider(),
                    field(false),
                  ],
                ),
                PositionedDirectional(
                  end: 58,
                  child: Material(
                    color: b.soft,
                    shape: const CircleBorder(),
                    child: IconButton(
                      key: const Key('swap'),
                      tooltip: s.swap,
                      icon: const Icon(Icons.swap_vert),
                      onPressed: () => setState(() {
                        final String x = _from;
                        _from = _to;
                        _to = x;
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickWhen,
                  icon: const Icon(Icons.schedule, size: 20),
                  label: Text(
                    _when == null
                        ? tr('Leaving now', 'अभी निकलना है', 'ابھی نکلنا ہے')
                        : '${day3(_when!)}, ${_when!.day} ${mon3(_when!)} · ${clock(nowMinutes(_when))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (_when != null)
                IconButton(
                  tooltip: tr('Leaving now', 'अभी निकलना है', 'ابھی نکلنا ہے'),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _when = null),
                ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const Key('find'),
            onPressed: () => _go(_from, _to),
            icon: const Icon(Icons.search),
            label: Text(s.search),
          ),
          if (gt.favourites.isNotEmpty) ...<Widget>[
            SectionTitle(tr('Your routes', 'आपके रूट', 'آپ کے روٹ')),
            for (final Route2 r in gt.favourites.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FavouriteCard(r, key: ValueKey<Route2>(r)),
              ),
          ],
          if (gt.recent.isNotEmpty) ...<Widget>[
            SectionTitle(
              tr('Searched before', 'पहले खोजे गए', 'پہلے تلاش کیے گئے'),
              trailing: TextButton(
                onPressed: gt.clearRecent,
                child: Text(tr('Clear', 'हटाएँ', 'ہٹائیں')),
              ),
            ),
            for (final Route2 r
                in gt.recent
                    .where(
                      (Route2 r) =>
                          r.city == gt.city && !gt.favourites.contains(r),
                    )
                    .take(4))
              ListTile(
                contentPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                leading: const Icon(Icons.history),
                title: Text(
                  fromTo(r.from, r.to),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  setState(() {
                    _from = r.from;
                    _to = r.to;
                  });
                  _go(r.from, r.to);
                },
              ),
          ],
          const SizedBox(height: 18),
          _Link(
            Icons.train,
            tr(
              'Long-distance trains',
              'लंबी दूरी की ट्रेनें',
              'لمبی دوری کی ٹرینیں',
            ),
            tr(
              'Timings, live running and PNR on the official sites',
              'समय, लाइव स्थिति और PNR सरकारी साइट पर',
              'وقت، لائیو صورتِ حال اور PNR سرکاری سائٹ پر',
            ),
            () => push(context, const TrainsScreen()),
          ),
          const SizedBox(height: 8),
          _Link(
            Icons.format_list_bulleted,
            tr('All timetables', 'सभी टाइमटेबल', 'تمام ٹائم ٹیبل'),
            tr(
              'Every line and stop, city by city',
              'शहर के हिसाब से हर लाइन और स्टॉप',
              'شہر کے حساب سے ہر لائن اور اسٹاپ',
            ),
            () => push(context, const TimetablesScreen()),
          ),
          DistrictRoutes(key: ValueKey<Area>(gt.area)),
        ],
      ),
    );
  }

  static String _have() {
    final Set<Kind> k = Timetables.instance.kindsOf(gt.city);
    if (k.isEmpty) {
      return tr(
        'E-rickshaws, autos, jeeps and buses added by people like you.',
        'आप जैसे लोगों द्वारा जोड़े गए ई-रिक्शा, ऑटो, जीप और बसें।',
        'آپ جیسے لوگوں کے جوڑے ہوئے ای رکشا، آٹو، جیپ اور بسیں۔',
      );
    }
    final String kinds = <String>[
      for (final Kind x in Kind.values)
        if (k.contains(x)) kindName(x),
    ].join(', ');
    return tr(
      '$kinds. Works without internet.',
      '$kinds। बिना इंटरनेट के चलता है।',
      '$kinds۔ انٹرنیٹ کے بغیر چلتا ہے۔',
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.icon, this.title, this.sub, this.onTap);
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: onTap,
    child: Row(
      children: <Widget>[
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  fontSize: 13.5,
                  color: Brand.of(context).muted,
                ),
              ),
            ],
          ),
        ),
        Icon(Icons.chevron_right, color: Brand.of(context).muted),
      ],
    ),
  );
}

/// A saved route with its next two departures.
class FavouriteCard extends StatefulWidget {
  const FavouriteCard(this.route, {super.key, this.trailing});
  final Route2 route;
  final Widget? trailing;
  @override
  State<FavouriteCard> createState() => _FavouriteCardState();
}

class _FavouriteCardState extends State<FavouriteCard> {
  Network? _net;
  Spot? _a, _b;

  @override
  void initState() {
    super.initState();
    if (widget.route.city.isEmpty) return;
    unawaited(
      Timetables.instance.network(widget.route.city).then((Network n) {
        if (!mounted) return;
        setState(() {
          _net = n;
          _a = n.named(widget.route.from);
          _b = n.named(widget.route.to);
        });
      }, onError: (_) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Route2 r = widget.route;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () =>
          push(context, ResultsScreen(from: r.from, to: r.to, city: r.city)),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  fromTo(
                    _a == null ? r.from : spotName(_a!),
                    _b == null ? r.to : spotName(_b!),
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_net != null && _a != null && _b != null)
                  Ticking(
                    builder: (BuildContext context, DateTime now) {
                      final int m = nowMinutes(now);
                      final List<Departure> next = _net!.direct(
                        _a!,
                        _b!,
                        now,
                        m,
                        limit: 2,
                      );
                      if (next.isEmpty)
                        return Note(
                          tr(
                            'See ways with a change',
                            'बदलकर जाने के रास्ते देखें',
                            'بدل کر جانے کے راستے دیکھیں',
                          ),
                        );
                      return Wrap(
                        spacing: 10,
                        children: <Widget>[
                          Text(
                            clock(next.first.dep),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontFeatures: kTabular,
                            ),
                          ),
                          Countdown(next.first.dep - m),
                          if (next.length > 1)
                            Note(
                              tr(
                                'then ${clock(next[1].dep)}',
                                'फिर ${clock(next[1].dep)}',
                                'پھر ${clock(next[1].dep)}',
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
          widget.trailing ??
              Icon(Icons.chevron_right, color: Brand.of(context).muted),
        ],
      ),
    );
  }
}

/// Routes that people have added in the chosen district.
class DistrictRoutes extends StatefulWidget {
  const DistrictRoutes({super.key});
  @override
  State<DistrictRoutes> createState() => _DistrictRoutesState();
}

class _DistrictRoutesState extends State<DistrictRoutes> {
  static final Map<Area, List<Trip>> _kept =
      <Area, List<Trip>>{}; // one read per district per session
  late Future<List<Trip>>? _trips = gt.area.isComplete ? _load() : null;

  Future<List<Trip>> _load({bool again = false}) async {
    final Area a = gt.area;
    if (!again && _kept[a] != null) return _kept[a]!;
    return _kept[a] = await TripRepository.instance.browseDistrict(
      a,
      savedOnly: settings.lowData && !again,
    );
  }

  void _reload() {
    final Future<List<Trip>> f = _load(again: true);
    setState(() => _trips = f);
  }

  Future<void> _add() async {
    if (await AddRouteScreen.open(context) && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    if (_trips == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionTitle(
          tr(
            'Added in ${gt.area.district}',
            '${gt.area.district} में जोड़े गए',
            '${gt.area.district} میں جوڑے گئے',
          ),
          trailing: IconButton(
            tooltip: tr('Refresh', 'ताज़ा करें', 'تازہ کریں'),
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
        ),
        FutureBuilder<List<Trip>>(
          future: _trips,
          builder: (BuildContext context, AsyncSnapshot<List<Trip>> snap) {
            if (snap.connectionState != ConnectionState.done)
              return const Busy();
            if (snap.hasError) {
              return Note(
                tr(
                  'Could not load these routes. Check your internet and refresh.',
                  'ये रूट नहीं आ सके। इंटरनेट देखें और ताज़ा करें।',
                  'یہ روٹ نہیں آ سکے۔ انٹرنیٹ دیکھیں اور تازہ کریں۔',
                ),
                icon: Icons.wifi_off,
              );
            }
            final List<Trip> list = snap.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Note(
                      tr(
                        'Nobody has added a route here yet. Yours can be the first.',
                        'यहाँ अभी किसी ने रूट नहीं जोड़ा। पहला रूट आपका हो सकता है।',
                        'یہاں ابھی کسی نے روٹ نہیں جوڑا۔ پہلا روٹ آپ کا ہو سکتا ہے۔',
                      ),
                    ),
                  ),
                for (final Trip t in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TripCard(
                      trip: t,
                      fromIndex: 0,
                      onTap: () => push(context, TripDetailScreen(trip: t)),
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(s.addRoute),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
