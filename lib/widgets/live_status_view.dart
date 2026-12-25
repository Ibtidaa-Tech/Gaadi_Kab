import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../logic/schedule.dart';
import '../models/live_status.dart';

/// "Late by 30 min", "Cancelled today", ...
String liveText(S s, LiveStatus l) {
  return switch (l.state) {
    LiveState.onTime => s.statusOnTime,
    LiveState.delayed => s.lateBy(l.delayMin ?? 0),
    LiveState.cancelled => s.statusCancelled,
    LiveState.rescheduled => s.rescheduledTo(displayTime(l.newTime)),
    LiveState.diverted => s.statusDiverted,
  };
}

IconData liveIcon(LiveState state) {
  return switch (state) {
    LiveState.onTime => Icons.check_circle,
    LiveState.delayed => Icons.schedule,
    LiveState.cancelled => Icons.cancel,
    LiveState.rescheduled => Icons.update,
    LiveState.diverted => Icons.alt_route,
  };
}

Color liveColor(BuildContext context, LiveState state) {
  final scheme = Theme.of(context).colorScheme;
  return switch (state) {
    LiveState.onTime => scheme.primary,
    LiveState.cancelled => scheme.error,
    LiveState.delayed ||
    LiveState.rescheduled ||
    LiveState.diverted => Colors.orange.shade800,
  };
}

/// One line: icon + status + note, and when it was updated.
class LiveStatusLine extends StatelessWidget {
  const LiveStatusLine({super.key, required this.status, this.large = false});

  final LiveStatus status;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final color = liveColor(context, status.state);
    final at = status.at;
    final main = status.note.isEmpty
        ? liveText(s, status)
        : '${liveText(s, status)} — ${status.note}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(liveIcon(status.state), color: color, size: large ? 24 : 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                main,
                style:
                    (large
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.bodyMedium)
                        ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
              if (at != null)
                Text(
                  s.updatedAtTime(displayTime(hhmm(at.hour, at.minute))),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
