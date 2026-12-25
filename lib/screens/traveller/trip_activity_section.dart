import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../logic/activity_summary.dart';
import '../../logic/clock.dart';
import '../../logic/schedule.dart';
import '../../models/activity.dart';
import '../../models/trip.dart';
import '../../services/activity_repository.dart';
import '../../services/auth_service.dart';
import '../../widgets/sign_in_prompt.dart';
import 'activity_sheets.dart';
import '../../kit/widgets.dart';

/// On the trip details screen: what travellers say today (reports and
/// "I'll join"), and fares they paid. Everyone can see it; reporting needs
/// a Google sign-in.
class TripActivitySection extends StatefulWidget {
  const TripActivitySection({
    super.key,
    required this.trip,
    required this.fromIndex,
  });

  final Trip trip;

  /// The traveller's starting stop from search, or -1.
  final int fromIndex;

  @override
  State<TripActivitySection> createState() => _TripActivitySectionState();
}

class _TripActivitySectionState extends State<TripActivitySection> {
  late final String _today = isoDate(DateTime.now());
  late final Stream<List<PassengerReport>> _reports = ActivityRepository
      .instance
      .watchReports(widget.trip.id, _today);
  late final Stream<List<JoinIntent>> _joins = ActivityRepository.instance
      .watchJoins(widget.trip.id, _today);
  late final Stream<List<FareReport>> _fares = ActivityRepository.instance
      .watchFares(widget.trip.id);

  String? get _uid => AuthService.instance.currentUser?.uid;

  /// Where this traveller boards: their search "From", else the first stop.
  int get _defaultStop {
    final last = widget.trip.stops.length - 2;
    final i = widget.fromIndex;
    return (i >= 0 && i <= last) ? i : 0;
  }

  /// Signs in if needed, then runs [open] with the uid. Refreshes afterwards
  /// so "your report" shows correctly.
  Future<void> _withUser(Future<void> Function(String uid) open) async {
    final user = await ensureSignedIn(context);
    if (user == null || !mounted) return;
    await open(user.uid);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final runsToday = widget.trip.runsOn(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (runsToday)
          _Box(
            title: s.travellersToday,
            children: [
              _reportsView(s),
              const Divider(height: 24),
              _joinsView(s),
            ],
          ),
        _Box(title: s.faresPaid, children: [_faresView(s)]),
      ],
    );
  }

  Widget _reportsView(S s) {
    return StreamBuilder<List<PassengerReport>>(
      stream: _reports,
      builder: (context, snap) {
        final list = snap.data ?? const <PassengerReport>[];
        final groups = summarizeReports(list);
        final uid = _uid;
        PassengerReport? mine;
        for (final r in list) {
          if (uid != null && r.uid == uid) mine = r;
        }
        final myReport = mine;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (groups.isEmpty) Text(s.noReportsYet),
            for (final g in groups.take(6)) _ReportLine(group: g),
            const SizedBox(height: 8),
            if (myReport != null)
              Text(
                s.yourReport(
                  '${reportKindLabel(s, myReport.kind)} · ${myReport.place}',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.record_voice_over_outlined),
                label: Text(
                  myReport == null ? s.reportButton : s.changeMyReport,
                ),
                onPressed: () => _withUser(
                  (uid) => showReportSheet(
                    context,
                    trip: widget.trip,
                    uid: uid,
                    defaultStop: _defaultStop,
                    existing: myReport,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _joinsView(S s) {
    return StreamBuilder<List<JoinIntent>>(
      stream: _joins,
      builder: (context, snap) {
        final list = snap.data ?? const <JoinIntent>[];
        final sum = summarizeJoins(list);
        final uid = _uid;
        JoinIntent? mine;
        for (final j in list) {
          if (uid != null && j.uid == uid) mine = j;
        }
        final myJoin = mine;
        final theme = Theme.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sum.totalPeople == 0)
              Text(s.noJoinsYet)
            else ...[
              Text(
                s.joiningCount(sum.totalPeople),
                style: theme.textTheme.titleSmall,
              ),
              Text(
                sum.byPlace.entries
                    .map((e) => '${e.key} ${e.value}')
                    .join(' · '),
              ),
              if (sum.sharedGroups > 0)
                Text(
                  s.sharedGender(
                    sum.sharedGroups,
                    sum.sharedMale,
                    sum.sharedFemale,
                  ),
                  style: theme.textTheme.bodySmall,
                ),
            ],
            const SizedBox(height: 8),
            if (myJoin != null)
              Text(
                s.youAreJoining(myJoin.people, myJoin.place),
                style: theme.textTheme.bodySmall,
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.group_add_outlined),
                label: Text(myJoin == null ? s.joinButton : s.changeJoin),
                onPressed: () => _withUser(
                  (uid) => showJoinSheet(
                    context,
                    trip: widget.trip,
                    uid: uid,
                    defaultStop: _defaultStop,
                    existing: myJoin,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _faresView(S s) {
    return StreamBuilder<List<FareReport>>(
      stream: _fares,
      builder: (context, snap) {
        final list = snap.data ?? const <FareReport>[];
        final byStretch = faresByStretch(list);
        final uid = _uid;
        FareReport? mine;
        for (final f in list) {
          if (uid != null && f.uid == uid) mine = f;
        }
        final myFare = mine;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (byStretch.isEmpty) Text(s.noFaresYet),
            for (final e in byStretch.entries.take(4))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('${e.key}: ${fareSummaryText(s, e.value)}'),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.currency_rupee),
                label: Text(myFare == null ? s.reportFare : s.changeMyFare),
                onPressed: () => _withUser(
                  (uid) => showFareSheet(
                    context,
                    trip: widget.trip,
                    uid: uid,
                    defaultFrom: _defaultStop,
                    existing: myFare,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// "₹30–₹45, usually ₹40 (5 reports)" or "₹40 (1 report)".
String fareSummaryText(S s, FareSummary f) => f.min == f.max
    ? s.fareSingle(f.min, f.count)
    : s.fareRange(f.min, f.max, f.median, f.count);

class _ReportLine extends StatelessWidget {
  const _ReportLine({required this.group});

  final ReportGroup group;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    final (IconData icon, Color color, String text) = switch (group.kind) {
      ReportKind.waiting => (
        Icons.hourglass_bottom,
        Colors.orange.shade800,
        s.groupWaiting(group.count, group.place),
      ),
      ReportKind.came => (
        Icons.check_circle,
        theme.colorScheme.primary,
        s.groupCame(group.count, group.place),
      ),
      ReportKind.notCame => (
        Icons.cancel,
        theme.colorScheme.error,
        s.groupNotCame(group.count, group.place),
      ),
    };
    final latest = group.latest;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              latest == null
                  ? text
                  : '$text · ${s.latestAt(displayTime(hhmm(latest.hour, latest.minute)))}',
            ),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(title),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}
