import 'package:flutter/material.dart';

import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../logic/schedule.dart';
import '../models/trip.dart';
import '../models/trip_source.dart';
import '../native.dart';
import '../services/auth_service.dart';
import '../services/config_service.dart';
import '../services/driver_repository.dart';
import '../services/trip_repository.dart';
import '../ui/errors.dart';
import '../widgets/live_status_view.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/trip_card.dart';
import 'common.dart';
import 'driver/driver_gate.dart';
import 'driver/trip_form_screen.dart';
import 'safety_tab.dart';
import 'traveller/report_problem_sheet.dart';
import 'traveller/trip_activity_section.dart';
import 'traveller/trust_panel.dart';

/// Full details of one trip, for travellers and for the driver.
/// Listens to the trip, so a status change from the driver shows up here
/// without searching again (one read, then only changes).
class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({super.key, required this.trip, this.fromIndex = -1});

  final Trip trip;

  /// The traveller's starting stop (highlighted), or -1.
  final int fromIndex;

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late final Stream<Trip?> _stream = TripRepository.instance.watchOne(
    widget.trip.id,
  );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.tripDetails),
        actions: [
          IconButton(
            tooltip: tr('Read aloud', 'पढ़कर सुनाएँ', 'پڑھ کر سنائیں'),
            icon: const Icon(Icons.volume_up_outlined),
            onPressed: () => Native.speak(
              '${widget.trip.fromPlace}, ${widget.trip.toPlace}. ${timingLine(s, widget.trip, widget.fromIndex)}. ${scheduleLine(s, widget.trip)}.',
            ),
          ),
          IconButton(
            tooltip: tr('Share', 'शेयर करें', 'شیئر کریں'),
            icon: const Icon(Icons.share_outlined),
            onPressed: () => shareText(tripText(s, widget.trip)),
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<Trip?>(
          stream: _stream,
          initialData: widget.trip,
          builder: (context, snap) {
            // Keep showing the last known trip if the stream errors or the
            // trip was removed.
            final trip = snap.data ?? widget.trip;
            return _TripDetails(trip: trip, fromIndex: widget.fromIndex);
          },
        ),
      ),
    );
  }
}

class _TripDetails extends StatelessWidget {
  const _TripDetails({required this.trip, required this.fromIndex});

  final Trip trip;
  final int fromIndex;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final now = DateTime.now();
    final live = trip.liveOn(now);
    final int start = fromIndex < 0 ? 0 : fromIndex;
    final int? next = trip.runsOn(now)
        ? trip.nextAt(start, nowMinutes(now))
        : null;
    final bool mine = AuthService.instance.currentUser?.uid == trip.driverId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          fromTo(trip.fromPlace, trip.toPlace),
          style: const TextStyle(
            fontSize: 22,
            height: 1.25,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          timingLine(s, trip, fromIndex),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        if (next != null && trip.timing != TimingKind.whenFull) ...[
          const SizedBox(height: 4),
          Ticking(
            builder: (_, DateTime t) =>
                Countdown(next - nowMinutes(t), big: true),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => askReminder(
                  context,
                  title:
                      '${trip.vehicleType.label(s)} · ${fromTo(trip.fromPlace, trip.toPlace)}',
                  minute:
                      minutesOf(trip.timeAtStop(start)) ??
                      next ??
                      minutesOf(trip.windowStart) ??
                      0,
                  date: now,
                  days: trip.scheduleKind == ScheduleKind.daily
                      ? trip.days
                      : const [],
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
                    route: fromTo(trip.fromPlace, trip.toPlace),
                    vehicle: trip.vehicleNumber.isEmpty
                        ? trip.vehicleType.label(s)
                        : trip.vehicleNumber,
                    arrives: displayTime(
                      trip.timeAtStop(trip.stops.length - 1),
                    ),
                  ),
                ),
                icon: const Icon(Icons.shield_outlined),
                label: Text(tr('Tell family', 'घर बताएँ', 'گھر بتائیں')),
              ),
            ),
          ],
        ),
        if (!trip.isVerified) TrustPanel(trip: trip, mine: mine),
        // Only a driver can say what the vehicle is doing today, so there is
        // no status line on a route somebody else added.
        if (trip.isVerified && trip.runsOn(now))
          _Section(
            title: s.todayStatus,
            child: live == null
                ? Text(s.noStatusToday)
                : LiveStatusLine(status: live, large: true),
          ),
        _Section(
          title: s.stops,
          child: Column(
            children: [
              for (var i = 0; i < trip.stops.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Icon(
                        i == 0
                            ? Icons.trip_origin
                            : i == trip.stops.length - 1
                            ? Icons.place
                            : Icons.circle,
                        size: i == 0 || i == trip.stops.length - 1 ? 20 : 9,
                        color: Brand.of(context).accentText,
                      ),
                      SizedBox(
                        width: i == 0 || i == trip.stops.length - 1 ? 12 : 23,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trip.stops[i].place,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: i == start
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                            ?_stopSubtitle(trip.stops[i]),
                          ],
                        ),
                      ),
                      if (trip.timeAtStop(i) != null)
                        Text(
                          displayTime(trip.timeAtStop(i)),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabular,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        SectionTitle(tr('Details', 'जानकारी', 'تفصیل')),
        Panel(
          child: Column(
            children: [
              KeyValue(s.schedule, scheduleLine(s, trip)),
              KeyValue(s.vehicle, vehicleLine(s, trip)),
              if (trip.seats > 0)
                KeyValue(tr('Seats', 'सीटें', 'سیٹیں'), '${trip.seats}'),
              KeyValue(
                tr('Fare', 'किराया', 'کرایہ'),
                trip.fare == null ? s.fareNotGiven : rupees(trip.fare!),
              ),
              if (trip.notes.isNotEmpty) KeyValue(s.notes, trip.notes),
              KeyValue(
                tr('Added by', 'किसने जोड़ा', 'کس نے جوڑا'),
                trip.isVerified
                    ? trip.driverName
                    : trip.source == TripSource.admin
                    ? 'Ibtidaa Tech'
                    : mine
                    ? tr('You', 'आपने', 'آپ نے')
                    : tr('A traveller', 'एक यात्री ने', 'ایک مسافر نے'),
              ),
              if (trip.updatedAt != null)
                KeyValue(
                  tr('Last changed', 'पिछला बदलाव', 'پچھلی تبدیلی'),
                  fmtDate(trip.updatedAt!),
                ),
            ],
          ),
        ),
        TripActivitySection(trip: trip, fromIndex: fromIndex),
        ValueListenableBuilder<bool>(
          valueListenable: ConfigService.instance.driversOn,
          builder: (_, on, _) => on && !trip.isVerified && trip.active
              ? _ClaimRoute(trip: trip)
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),
        Note(s.timingsMayChange),
        _ReportProblem(trip: trip),
        RouteOwnerTools(trip: trip),
      ],
    );
  }

  /// "Bus stand · Sitamarhi, Bihar", whichever parts are known.
  Widget? _stopSubtitle(Stop stop) {
    final parts = [
      stop.spot.trim(),
      stop.area.label,
    ].where((p) => p.isNotEmpty).toList();
    return parts.isEmpty ? null : Text(parts.join(' · '));
  }
}

/// "This is my vehicle", on an unverified route a driver can take over.
///
/// Shown to anybody signed in or not — nothing is read to decide whether to
/// show it, because that would be a document read every time anybody opened
/// any unverified route. Whether this person really is an active driver is
/// checked when they tap, and again by firestore.rules.
class _ClaimRoute extends StatefulWidget {
  const _ClaimRoute({required this.trip});

  final Trip trip;

  @override
  State<_ClaimRoute> createState() => _ClaimRouteState();
}

class _ClaimRouteState extends State<_ClaimRoute> {
  bool _busy = false;

  Future<void> _claim() async {
    final s = S.of(context);
    final user = await ensureSignedIn(context);
    if (user == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final profile = await DriverRepository.instance.getOne(user.uid);
      if (!mounted) return;
      // Not a driver yet, or blocked: the driver area explains what to do,
      // and firestore.rules would refuse the posting anyway.
      if (profile == null || !profile.isActive) {
        await Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const DriverGate()));
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TripFormScreen(driver: profile, claiming: widget.trip),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.claimRoute,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              s.claimRouteExplain,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.tonalIcon(
                onPressed: _busy ? null : _claim,
                icon: const Icon(Icons.directions_bus),
                label: Text(s.claimRouteTitle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Report a problem" on every listing, driver-posted or not.
///
/// Whether this person already reported this listing is NOT looked up when
/// the trip opens: that would be a document read every time anybody opened
/// any trip. The button changes only after they report in this session, and
/// because a complaint's id is `{uid}__{tripId}`, reporting twice overwrites
/// rather than filing a duplicate.
class _ReportProblem extends StatefulWidget {
  const _ReportProblem({required this.trip});

  final Trip trip;

  @override
  State<_ReportProblem> createState() => _ReportProblemState();
}

class _ReportProblemState extends State<_ReportProblem> {
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (_sent) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              s.reportAlreadySent,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () async {
          final sent = await ReportProblemSheet.open(context, widget.trip);
          if (sent && mounted) setState(() => _sent = true);
        },
        icon: const Icon(Icons.flag_outlined),
        label: Text(s.reportProblem),
      ),
    );
  }
}

/// The route as a message.
String tripText(S s, Trip t) => [
  fromTo(t.fromPlace, t.toPlace),
  timingLine(s, t, 0),
  '${vehicleLine(s, t)} · ${scheduleLine(s, t)}',
  if (t.fare != null) '${tr('Fare', 'किराया', 'کرایہ')}: ₹${t.fare}',
  '',
  'GaadiTime · Ibtidaa Tech',
  appInfo.playUrl,
].join('\n');

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [SectionTitle(title), child],
  );
}
