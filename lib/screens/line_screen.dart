import 'package:flutter/material.dart';

import '../engine/network.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import 'common.dart';

/// One vehicle with every stop it makes, and the next ones on the same line.
class LineScreen extends StatelessWidget {
  const LineScreen({
    super.key,
    required this.net,
    required this.ride,
    required this.day,
  });
  final Network net;
  final Departure ride;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final Pattern p = ride.pattern;
    final List<int> next = net.more(ride, day, ride.dep, count: 8);
    final String here = stopName(net.stops[ride.stopAt(ride.board)]);
    return ToolPage(
      title: p.line.title,
      onShare: () => shareText(
        <String>[
          '${p.line.title}: ${fromTo(stopName(net.stops[p.base + p.stops.first]), headName(net, p))}',
          '$here: ${next.map(clock).join(', ')}',
          '',
          'GaadiTime · Ibtidaa Tech',
          appInfo.playUrl,
        ].join('\n'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[Flexible(child: LineChip(p))]),
          const SizedBox(height: 8),
          Text(
            fromTo(
              stopName(net.stops[p.base + p.stops.first]),
              headName(net, p),
            ),
            style: const TextStyle(
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (p.line.agency.isNotEmpty) Note(p.line.agency),
          SectionTitle(tr('From $here', '$here से', '$here سے')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final int t in next)
                ActionChip(
                  avatar: const Icon(Icons.notifications_none, size: 18),
                  label: Text(clock(t)),
                  onPressed: () => askReminder(
                    context,
                    title: '${p.line.title} · $here',
                    minute: t,
                    date: day,
                  ),
                ),
            ],
          ),
          if (ride.gap > 0) ...<Widget>[
            const SizedBox(height: 8),
            Note(
              tr(
                'Comes about every ${(ride.gap / 60).round()} min, so the minute can differ.',
                'लगभग हर ${(ride.gap / 60).round()} मिनट में आती है, इसलिए मिनट आगे-पीछे हो सकते हैं।',
                'تقریباً ہر ${(ride.gap / 60).round()} منٹ میں آتی ہے، اس لیے منٹ آگے پیچھے ہو سکتے ہیں۔',
              ),
            ),
          ],
          SectionTitle(tr('All stops', 'सभी स्टॉप', 'تمام اسٹاپ')),
          for (int i = 0; i < p.stops.length; i++)
            Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: b.line)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: <Widget>[
                  Icon(
                    i == ride.board ? Icons.radio_button_checked : Icons.circle,
                    size: i == ride.board ? 18 : 8,
                    color: i == ride.board
                        ? b.accentText
                        : lineColor(p.line, context),
                  ),
                  SizedBox(width: i == ride.board ? 10 : 20),
                  Expanded(
                    child: Text(
                      stopName(net.stops[p.base + p.stops[i]]),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: i == ride.board
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: i < ride.board ? b.muted : null,
                      ),
                    ),
                  ),
                  Text(
                    clock(ride.at(i)),
                    style: TextStyle(
                      fontFeatures: kTabular,
                      color: i < ride.board ? b.muted : null,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          PackCredit(<Pack>[p.pack]),
        ],
      ),
    );
  }
}
