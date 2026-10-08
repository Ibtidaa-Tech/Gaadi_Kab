import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../logic/schedule.dart';
import '../models/trip.dart';
import 'live_status_view.dart';

/// One-line vehicle label: "Auto / tempo (tempo) · BR06PA1234".
String vehicleLine(S s, Trip trip) {
  final local = trip.vehicleLocalName.isEmpty ? '' : ' (${trip.vehicleLocalName})';
  return '${trip.vehicleType.label(s)}$local · ${trip.vehicleNumber}';
}

/// "Leaves Pupri at 7:30 AM" / "Leaves when full, usually 7:00 AM – 9:00 AM".
/// [fromIndex] is the traveller's starting stop, or -1 for the trip's start.
String timingLine(S s, Trip trip, int fromIndex) {
  if (trip.timing == TimingKind.whenFull) {
    return '${s.leavesWhenFull}, '
        '${s.usuallyBetween(displayTime(trip.windowStart), displayTime(trip.windowEnd))}';
  }
  final i = fromIndex < 0 ? 0 : fromIndex;
  final place = trip.stops.isEmpty ? '' : trip.stops[i].place;
  final time = trip.timeAtStop(i);
  if (time == null) return s.timeNotGivenAt(place);
  return s.departsAt(place, displayTime(time));
}

/// "Every day" / "Mon, Wed, Fri" / "On 26/09/2026".
String scheduleLine(S s, Trip trip) {
  if (trip.scheduleKind == ScheduleKind.once) {
    return s.onDate(displayDate(trip.date));
  }
  if (trip.days.length == 7) return s.daily;
  final names = s.weekdaysShort;
  return trip.days
      .where((d) => d >= 1 && d <= 7)
      .map((d) => names[d - 1])
      .join(', ');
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
    final s = S.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final runsToday = trip.runsOn(now);
    final live = trip.liveOn(now);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${trip.fromPlace} → ${trip.toPlace}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  ?trailing,
                ],
              ),
              if (trip.area.label.isNotEmpty)
                Text(trip.area.label, style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(timingLine(s, trip, fromIndex)),
              if (live != null) ...[
                const SizedBox(height: 6),
                LiveStatusLine(status: live),
              ],
              const SizedBox(height: 4),
              Text(vehicleLine(s, trip), style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Chip(
                    label: Text(runsToday ? s.today : s.notToday),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: runsToday
                        ? theme.colorScheme.primaryContainer
                        : null,
                  ),
                  Chip(
                    label: Text(scheduleLine(s, trip)),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(
                      trip.fare == null
                          ? s.fareNotGiven
                          : s.fareFullRoute(trip.fare!),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  // Nobody should mistake a route a traveller added for one
                  // the driver posted.
                  if (!trip.isVerified)
                    Chip(
                      avatar: Icon(
                        Icons.help_outline,
                        size: 16,
                        color: theme.colorScheme.onErrorContainer,
                      ),
                      label: Text(s.unverified),
                      backgroundColor: theme.colorScheme.errorContainer,
                      labelStyle: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              ?footer,
            ],
          ),
        ),
      ),
    );
  }
}
