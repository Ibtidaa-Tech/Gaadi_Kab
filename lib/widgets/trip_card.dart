import 'package:flutter/material.dart';

import '../kit/brand.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../logic/schedule.dart';
import '../logic/trust.dart';
import '../models/trip.dart';
import '../screens/common.dart';
import 'live_status_view.dart';

/// "Tempo, Vikram (Magic) · BR06PA1234 · Sharma Bus Service", as far as known.
String vehicleLine(S s, Trip t) => <String>[
  t.vehicleLocalName.isEmpty
      ? t.vehicleType.label(s)
      : '${t.vehicleType.label(s)} (${t.vehicleLocalName})',
  if (t.vehicleNumber.isNotEmpty) keep(t.vehicleNumber),
  if (t.operatorName.isNotEmpty) t.operatorName,
].join(' · ');

/// "Leaves Pupri at 7:30 AM", "Every 10 min, 6:00 AM to 9:00 PM".
/// [from] is the traveller's starting stop, or -1 for the start of the route.
String timingLine(S s, Trip t, int from) {
  switch (t.timing) {
    case TimingKind.whenFull:
      return '${s.leavesWhenFull}, ${s.usuallyBetween(displayTime(t.windowStart), displayTime(t.windowEnd))}';
    case TimingKind.frequent:
      final String a = displayTime(t.windowStart), b = displayTime(t.windowEnd);
      final int n = t.everyMin ?? 0;
      return tr(
        'Every $n min, $a to $b',
        'हर $n मिनट, $a से $b',
        'ہر $n منٹ، $a سے $b',
      );
    case TimingKind.fixed:
      final int i = from < 0 ? 0 : from;
      final String place = t.stops.isEmpty ? '' : t.stops[i].place;
      final String? time = t.timeAtStop(i);
      return time == null
          ? s.timeNotGivenAt(place)
          : s.departsAt(place, displayTime(time));
  }
}

/// "Every day", "Mon, Wed, Fri", "On 26 Sep 2026".
String scheduleLine(S s, Trip t) {
  if (t.scheduleKind == ScheduleKind.once) return s.onDate(displayDate(t.date));
  if (t.days.length == 7) return s.daily;
  return t.days
      .where((int d) => d >= 1 && d <= 7)
      .map((int d) => s.weekdaysShort[d - 1])
      .join(', ');
}

/// The word, icon and colour for how far a timing can be relied on.
(String, IconData, Color) trustLook(BuildContext context, Trip t) {
  final Brand b = Brand.of(context);
  final bool dark = Theme.of(context).brightness == Brightness.dark;
  final Color good = dark ? const Color(0xFF7BD88F) : const Color(0xFF1E7A2E);
  return switch (trustOf(t, DateTime.now())) {
    Trust.good => (
      tr(
        'Confirmed by ${t.okCount} people',
        '${t.okCount} लोगों ने पुष्टि की',
        '${t.okCount} لوگوں نے تصدیق کی',
      ),
      Icons.verified_outlined,
      good,
    ),
    Trust.some => (
      t.okCount == 1
          ? tr(
              'Confirmed by 1 person',
              '1 व्यक्ति ने पुष्टि की',
              '1 شخص نے تصدیق کی',
            )
          : tr(
              'Confirmed by ${t.okCount} people',
              '${t.okCount} लोगों ने पुष्टि की',
              '${t.okCount} لوگوں نے تصدیق کی',
            ),
      Icons.check,
      good,
    ),
    Trust.fresh => (
      tr('Not confirmed yet', 'अभी पुष्टि नहीं हुई', 'ابھی تصدیق نہیں ہوئی'),
      Icons.help_outline,
      b.muted,
    ),
    Trust.old => (
      tr(
        'Old timing, ask locally',
        'पुराना समय, वहाँ पूछ लें',
        'پرانا وقت، وہاں پوچھ لیں',
      ),
      Icons.history,
      dark ? const Color(0xFFFFC233) : const Color(0xFF8A5A00),
    ),
    Trust.doubtful => (
      tr(
        'People say this is wrong',
        'लोग कहते हैं यह गलत है',
        'لوگ کہتے ہیں یہ غلط ہے',
      ),
      Icons.error_outline,
      Theme.of(context).colorScheme.error,
    ),
  };
}

class TripCard extends StatelessWidget {
  const TripCard({
    super.key,
    required this.trip,
    required this.fromIndex,
    required this.onTap,
    this.trailing,
    this.footer,
  });

  final Trip trip;
  final int fromIndex;
  final VoidCallback onTap;
  final Widget? trailing;

  /// Extra row at the bottom (the driver's "update status" button).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    final Brand b = Brand.of(context);
    final (String word, IconData icon, Color color) = trustLook(context, trip);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                trip.vehicleType.icon,
                size: 24,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  fromTo(trip.fromPlace, trip.toPlace),
                  style: const TextStyle(
                    fontSize: 16.5,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (trip.fare != null)
                Text(
                  rupees(trip.fare!),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 6),
          Text(
            timingLine(s, trip, fromIndex),
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
          ),
          Ticking(
            seconds: 30,
            builder: (BuildContext context, DateTime now) {
              final live = trip.liveOn(now);
              final bool today = trip.runsOn(now);
              final int m = nowMinutes(now);
              final int? next = today && trip.timing != TimingKind.whenFull
                  ? trip.nextAt(fromIndex < 0 ? 0 : fromIndex, m)
                  : null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        '${vehicleLine(s, trip)} · ${scheduleLine(s, trip)}',
                        style: TextStyle(fontSize: 14, color: b.muted),
                      ),
                      if (!today)
                        Text(
                          s.notToday,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: b.muted,
                          ),
                        )
                      else if (next != null)
                        Countdown(next - m),
                    ],
                  ),
                  if (live != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: LiveStatusLine(status: live),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  word,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          ?footer,
        ],
      ),
    );
  }
}
