import 'package:flutter/material.dart';

import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../native.dart';
import 'common.dart';
import 'line_screen.dart';
import 'results_screen.dart';
import 'safety_tab.dart';

/// Step by step from one place to another.
class JourneyScreen extends StatelessWidget {
  const JourneyScreen({
    super.key,
    required this.net,
    required this.journey,
    required this.day,
    required this.from,
    required this.to,
  });
  final Network net;
  final Journey journey;
  final DateTime day;
  final String from, to;

  String _stop(int s) => stopName(net.stops[s]);

  List<String> get _steps => <String>[
    for (final Leg l in journey.legs)
      if (l.ride == null)
        tr(
          'Walk ${l.walk} min to ${_stop(l.toStop)}',
          '${_stop(l.toStop)} तक ${l.walk} मिनट पैदल चलें',
          '${_stop(l.toStop)} تک ${l.walk} منٹ پیدل چلیں',
        )
      else
        tr(
          '${clock(l.dep)}: take ${l.ride!.pattern.line.title} towards ${headName(net, l.ride!.pattern)} from ${_stop(l.ride!.stopAt(l.ride!.board))}, get off at ${_stop(l.ride!.stopAt(l.ride!.alight))} at ${clock(l.arr)}',
          '${clock(l.dep)}: ${_stop(l.ride!.stopAt(l.ride!.board))} से ${l.ride!.pattern.line.title} लें, ${headName(net, l.ride!.pattern)} की ओर। ${clock(l.arr)} पर ${_stop(l.ride!.stopAt(l.ride!.alight))} उतरें',
          '${clock(l.dep)}: ${_stop(l.ride!.stopAt(l.ride!.board))} سے ${l.ride!.pattern.line.title} لیں، ${headName(net, l.ride!.pattern)} کی طرف۔ ${clock(l.arr)} پر ${_stop(l.ride!.stopAt(l.ride!.alight))} اتریں',
        ),
  ];

  String _shareText() => <String>[
    '${fromTo(from, to)}, ${day3(day)} ${day.day} ${mon3(day)}',
    '',
    ..._steps,
    '',
    'GaadiTime · Ibtidaa Tech',
    appInfo.playUrl,
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final Leg first = journey.legs.firstWhere((Leg l) => l.ride != null);
    final String title =
        '${first.ride!.pattern.line.title} · ${fromTo(from, to)}';
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Your way', 'आपका रास्ता', 'آپ کا راستہ')),
        actions: <Widget>[
          IconButton(
            tooltip: tr('Read aloud', 'पढ़कर सुनाएँ', 'پڑھ کر سنائیں'),
            icon: const Icon(Icons.volume_up_outlined),
            onPressed: () => Native.speak(_steps.join('. ')),
          ),
          IconButton(
            tooltip: tr('Share', 'शेयर करें', 'شیئر کریں'),
            icon: const Icon(Icons.share_outlined),
            onPressed: () => shareText(_shareText()),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: <Widget>[
            Text(
              fromTo(from, to),
              style: const TextStyle(
                fontSize: 22,
                height: 1.25,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Note(
              <String>[
                '${day3(day)}, ${fmtDate(day)}',
                duration(journey.minutes),
                changesText(journey.changes),
              ].join(' · '),
            ),
            const SizedBox(height: 16),
            Panel(
              child: Column(
                children: <Widget>[
                  KeyValue(
                    tr('Leaves', 'निकलेगी', 'نکلے گی'),
                    clock(journey.dep),
                    strong: true,
                  ),
                  KeyValue(
                    tr('Reaches', 'पहुँचेगी', 'پہنچے گی'),
                    clock(journey.arr),
                  ),
                  if (journey.fare != null)
                    KeyValue(
                      tr('Fare', 'किराया', 'کرایہ'),
                      rupees(journey.fare!),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => askReminder(
                      context,
                      title: title,
                      minute: journey.dep,
                      date: day,
                    ),
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: Text(tr('Remind me', 'याद दिलाएँ', 'یاد دلائیں')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => push(
                      context,
                      ShareTripScreen(
                        route: fromTo(from, to),
                        vehicle: first.ride!.pattern.line.title,
                        arrives: clock(journey.arr),
                      ),
                    ),
                    icon: const Icon(Icons.shield_outlined),
                    label: Text(tr('Tell family', 'घर बताएँ', 'گھر بتائیں')),
                  ),
                ),
              ],
            ),
            SectionTitle(tr('Step by step', 'एक-एक कदम', 'ایک ایک قدم')),
            for (int i = 0; i < journey.legs.length; i++)
              journey.legs[i].ride == null
                  ? _walk(context, journey.legs[i])
                  : _Ride(net: net, ride: journey.legs[i].ride!, day: day),
            Row(
              children: <Widget>[
                Icon(Icons.place, color: b.accentText, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    to,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (journey.fare == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Note(
                  tr(
                    'The fare is not in this timetable.',
                    'इस टाइमटेबल में किराया नहीं दिया गया है।',
                    'اس ٹائم ٹیبل میں کرایہ نہیں دیا گیا ہے۔',
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Note(
                  tr(
                    'Ordinary single ticket. Cards, first class and AC cost differently.',
                    'साधारण एक तरफ़ का टिकट। कार्ड, फ़र्स्ट क्लास और AC का किराया अलग होता है।',
                    'عام یک طرفہ ٹکٹ۔ کارڈ، فرسٹ کلاس اور AC کا کرایہ الگ ہوتا ہے۔',
                  ),
                ),
              ),
            PackCredit(<Pack>{
              for (final Leg l in journey.legs)
                if (l.ride != null) l.ride!.pattern.pack,
            }),
          ],
        ),
      ),
    );
  }

  Widget _walk(BuildContext context, Leg l) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: <Widget>[
        Icon(Icons.directions_walk, color: Brand.of(context).muted, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            tr(
              'Walk ${l.walk} min to ${_stop(l.toStop)}',
              '${_stop(l.toStop)} तक ${l.walk} मिनट पैदल',
              '${_stop(l.toStop)} تک ${l.walk} منٹ پیدل',
            ),
            style: const TextStyle(fontSize: 15.5),
          ),
        ),
      ],
    ),
  );
}

class _Ride extends StatefulWidget {
  const _Ride({required this.net, required this.ride, required this.day});
  final Network net;
  final Departure ride;
  final DateTime day;
  @override
  State<_Ride> createState() => _RideState();
}

class _RideState extends State<_Ride> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final Departure d = widget.ride;
    final Brand b = Brand.of(context);
    final Color c = lineColor(d.pattern.line, context);
    Widget row(int at, {bool end = false}) => Padding(
      padding: EdgeInsets.symmetric(vertical: end ? 4 : 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              stopName(widget.net.stops[d.stopAt(at)]),
              style: TextStyle(
                fontSize: end ? 17 : 15,
                fontWeight: end ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            clock(d.at(at)),
            style: TextStyle(
              fontSize: end ? 17 : 14.5,
              fontWeight: end ? FontWeight.w700 : FontWeight.w400,
              fontFeatures: kTabular,
            ),
          ),
        ],
      ),
    );
    final int between = d.alight - d.board - 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Container(
                width: 6,
                decoration: BoxDecoration(
                  color: c,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  row(d.board, end: true),
                  const SizedBox(height: 2),
                  InkWell(
                    onTap: () => push(
                      context,
                      LineScreen(net: widget.net, ride: d, day: widget.day),
                    ),
                    child: Row(
                      children: <Widget>[
                        Flexible(child: LineChip(d.pattern)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tr(
                              'towards ${headName(widget.net, d.pattern)}',
                              '${headName(widget.net, d.pattern)} की ओर',
                              '${headName(widget.net, d.pattern)} کی طرف',
                            ),
                            style: TextStyle(color: b.muted, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (between > 0)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 40),
                      ),
                      onPressed: () => setState(() => _open = !_open),
                      child: Text(
                        _open
                            ? tr('Hide stops', 'स्टॉप छिपाएँ', 'اسٹاپ چھپائیں')
                            : tr(
                                '$between stops in between',
                                'बीच में $between स्टॉप',
                                'بیچ میں $between اسٹاپ',
                              ),
                      ),
                    )
                  else
                    const SizedBox(height: 6),
                  if (_open)
                    for (int i = d.board + 1; i < d.alight; i++) row(i),
                  row(d.alight, end: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
