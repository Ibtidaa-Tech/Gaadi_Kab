/// Pieces used on several screens.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../notify.dart';
import '../state.dart';

/// Builds again every [seconds], for countdowns.
class Ticking extends StatefulWidget {
  const Ticking({super.key, required this.builder, this.seconds = 15});
  final Widget Function(BuildContext context, DateTime now) builder;
  final int seconds;
  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> {
  late final Timer _t = Timer.periodic(
    Duration(seconds: widget.seconds),
    (_) => setState(() {}),
  );
  @override
  void initState() {
    super.initState();
    _t; // starts it
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}

IconData kindIcon(Kind k) => switch (k) {
  Kind.metro => Icons.subway_outlined,
  Kind.train => Icons.train_outlined,
  Kind.bus => Icons.directions_bus_outlined,
};

String kindName(Kind k) => switch (k) {
  Kind.metro => tr('Metro', 'मेट्रो', 'میٹرو'),
  Kind.train => tr('Local train', 'लोकल ट्रेन', 'لوکل ٹرین'),
  Kind.bus => tr('City bus', 'सिटी बस', 'سٹی بس'),
};

String _in(String en, String hi, String ur) => switch (appLang.value) {
  AppLang.hi when hi.isNotEmpty => hi,
  AppLang.ur when ur.isNotEmpty => ur,
  _ => en,
};
String spotName(Spot s) => _in(s.name, s.hi, s.ur);
String stopName(PackStop s) => _in(s.name, s.hi, s.ur);

/// Where a line is heading, in the reader's language when we know the stop.
String headName(Network n, Pattern p) {
  final PackStop last = n.stops[p.base + p.stops.last];
  return p.head.isEmpty || p.head == last.name ? stopName(last) : p.head;
}

String rupees(num fare) => keep(
  '₹${fare == fare.roundToDouble() ? fare.toInt() : fare.toStringAsFixed(2)}',
);

Color lineColor(PackRoute r, BuildContext context) {
  final int? v = int.tryParse(r.color, radix: 16);
  return v == null
      ? Theme.of(context).colorScheme.primary
      : Color(0xFF000000 | v);
}

/// The line's own colour with its name on it.
class LineChip extends StatelessWidget {
  const LineChip(this.pattern, {super.key});
  final Pattern pattern;
  @override
  Widget build(BuildContext context) {
    final Color c = lineColor(pattern.line, context);
    final Color ink = c.computeLuminance() > .45 ? kInk : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(kindIcon(pattern.pack.kind), size: 14, color: ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              pattern.line.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 13,
                height: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "in 8 min", green when it is time to go.
class Countdown extends StatelessWidget {
  const Countdown(this.minutes, {super.key, this.big = false});
  final int minutes;
  final bool big;
  @override
  Widget build(BuildContext context) => Text(
    inTime(minutes),
    style: TextStyle(
      fontSize: big ? 17 : 14,
      fontWeight: FontWeight.w700,
      color: minutes <= 10
          ? Brand.of(context).accentText
          : Brand.of(context).muted,
    ),
  );
}

/// A line of grey explanation.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon, this.warn = false});
  final String text;
  final IconData? icon;
  final bool warn;
  @override
  Widget build(BuildContext context) {
    final Color c = warn
        ? Theme.of(context).colorScheme.error
        : Brand.of(context).muted;
    final Widget t = Text(
      text,
      style: TextStyle(fontSize: 14, height: 1.4, color: c),
    );
    if (icon == null) return t;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 18, color: c),
        ),
        const SizedBox(width: 8),
        Expanded(child: t),
      ],
    );
  }
}

class Busy extends StatelessWidget {
  const Busy({super.key, this.text});
  final String? text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Column(
      children: <Widget>[
        const SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
        if (text != null) ...<Widget>[const SizedBox(height: 12), Note(text!)],
      ],
    ),
  );
}

/// Where the timetable came from, and a warning when it has run out.
class PackCredit extends StatelessWidget {
  const PackCredit(this.packs, {super.key});
  final Iterable<Pack> packs;
  @override
  Widget build(BuildContext context) {
    final List<Pack> old = <Pack>[
      for (final Pack p in packs)
        if (p.expired(DateTime.now())) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (old.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Note(
              tr(
                'This timetable is past its date (${old.map((Pack p) => kindName(p.kind)).toSet().join(', ')}). Timings may have changed.',
                'इस टाइमटेबल की तारीख निकल चुकी है (${old.map((Pack p) => kindName(p.kind)).toSet().join(', ')})। समय बदल गया हो सकता है।',
                'اس ٹائم ٹیبل کی تاریخ گزر چکی ہے (${old.map((Pack p) => kindName(p.kind)).toSet().join('، ')})۔ وقت بدل گیا ہو سکتا ہے۔',
              ),
              icon: Icons.warning_amber,
              warn: true,
            ),
          ),
        Note(
          tr(
            'Planned timings from open timetables, not live. GaadiTime is not a government or operator app.',
            'ये खुले टाइमटेबल के तय समय हैं, लाइव नहीं। GaadiTime सरकारी या ट्रांसपोर्ट कंपनी का ऐप नहीं है।',
            'یہ کھلے ٹائم ٹیبل کے مقررہ وقت ہیں، لائیو نہیں۔ GaadiTime سرکاری یا ٹرانسپورٹ کمپنی کی ایپ نہیں ہے۔',
          ),
        ),
        for (final String c in <String>{
          for (final Pack p in packs) '${p.credit} · ${p.licence}',
        })
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              c,
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 12, color: Brand.of(context).muted),
            ),
          ),
      ],
    );
  }
}

/// Where the person is, asking once if [ask]. Null when it is not allowed.
Future<Position?> locate({bool ask = false}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    LocationPermission p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && ask)
      p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever)
      return null;
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      return await Geolocator.getLastKnownPosition();
    }
  } catch (_) {
    return null;
  }
}

Future<void> openUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

Future<void> call(String number) => openUrl('tel:$number');

/// WhatsApp when it is there, otherwise the phone's own share list.
Future<void> shareText(String text) async {
  tick();
  await Share.share(text);
}

/// Asks when to be reminded about a vehicle that leaves at [minute].
Future<void> askReminder(
  BuildContext context, {
  required String title,
  required int minute,
  required DateTime date,
  List<int> days = const <int>[],
}) async {
  int before = 10;
  bool daily = days.isNotEmpty;
  final Set<int> on = <int>{...days};
  final bool? yes = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (BuildContext context) => StatefulBuilder(
      builder: (BuildContext context, StateSetter set) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              tr(
                'Remind me to leave',
                'निकलने की याद दिलाएँ',
                'نکلنے کی یاد دلائیں',
              ),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Note('$title · ${clock(minute)}'),
            SectionTitle(
              tr('How long before?', 'कितनी देर पहले?', 'کتنی دیر پہلے؟'),
            ),
            Pick<int>(
              value: before,
              options: <int, String>{
                for (final int m in <int>[5, 10, 20, 30, 60]) m: duration(m),
              },
              onChanged: (int v) => set(() => before = v),
            ),
            SectionTitle(tr('How often?', 'कितनी बार?', 'کتنی بار؟')),
            Pick<bool>(
              value: daily,
              options: <bool, String>{
                false: tr('Once', 'एक बार', 'ایک بار'),
                true: tr('Every week', 'हर हफ़्ते', 'ہر ہفتے'),
              },
              onChanged: (bool v) => set(() {
                daily = v;
                if (v && on.isEmpty) on.addAll(<int>[1, 2, 3, 4, 5, 6]);
              }),
            ),
            if (daily) ...<Widget>[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (int d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(S.of(context).weekdaysShort[d - 1]),
                      selected: on.contains(d),
                      onSelected: (bool v) =>
                          set(() => v ? on.add(d) : on.remove(d)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: daily && on.isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(
                tr('Set reminder', 'रिमाइंडर लगाएँ', 'یاد دہانی لگائیں'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (yes != true || !context.mounted) return;
  final Reminder r = Reminder(
    id: DateTime.now().millisecondsSinceEpoch ~/ 1000 % 100000000,
    title: title,
    minute: minute,
    before: before,
    days: daily ? (on.toList()..sort()) : const <int>[],
    date: DateTime(date.year, date.month, date.day),
  );
  final DateTime? at = r.next(DateTime.now());
  if (at == null) {
    toast(
      context,
      tr(
        'That time has already passed.',
        'वह समय निकल चुका है।',
        'وہ وقت گزر چکا ہے۔',
      ),
    );
    return;
  }
  final bool ok = await Notify.allowed(ask: true);
  if (!context.mounted) return;
  if (!ok) {
    toast(
      context,
      tr(
        'Allow notifications for GaadiTime in your phone settings.',
        'फ़ोन की सेटिंग में GaadiTime के नोटिफ़िकेशन चालू करें।',
        'فون کی سیٹنگ میں GaadiTime کے نوٹیفکیشن چالو کریں۔',
      ),
    );
    return;
  }
  if (!await Notify.exact() && context.mounted) {
    final bool? go = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: Text(
          tr(
            'Remind me on time',
            'ठीक समय पर याद दिलाएँ',
            'ٹھیک وقت پر یاد دلائیں',
          ),
        ),
        content: Text(
          tr(
            'Your phone may show this a few minutes late. To get it on the minute, allow alarms for GaadiTime on the next screen.',
            'आपका फ़ोन इसे कुछ मिनट देर से दिखा सकता है। ठीक समय पर पाने के लिए अगली स्क्रीन पर GaadiTime को अलार्म की अनुमति दें।',
            'آپ کا فون اسے کچھ منٹ دیر سے دکھا سکتا ہے۔ ٹھیک وقت پر پانے کے لیے اگلی اسکرین پر GaadiTime کو الارم کی اجازت دیں۔',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(tr('Not now', 'अभी नहीं', 'ابھی نہیں')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr('Open setting', 'सेटिंग खोलें', 'سیٹنگ کھولیں')),
          ),
        ],
      ),
    );
    if (go == true) await Notify.exact(ask: true);
  }
  await gt.addReminder(r);
  if (context.mounted) {
    toast(
      context,
      tr(
        'We will remind you at ${clock(at.hour * 60 + at.minute)}.',
        '${clock(at.hour * 60 + at.minute)} पर याद दिलाएँगे।',
        '${clock(at.hour * 60 + at.minute)} پر یاد دلائیں گے۔',
      ),
    );
  }
}
