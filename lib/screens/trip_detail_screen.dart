import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../logic/schedule.dart';
import '../models/trip.dart';
import '../models/trip_source.dart';
import '../services/auth_service.dart';
import '../services/driver_repository.dart';
import '../services/trip_repository.dart';
import '../ui/errors.dart';
import '../widgets/live_status_view.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/trip_card.dart';
import 'driver/driver_gate.dart';
import 'driver/trip_form_screen.dart';
import 'traveller/report_problem_sheet.dart';
import 'traveller/trip_activity_section.dart';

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
  late final Stream<Trip?> _stream =
      TripRepository.instance.watchOne(widget.trip.id);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.tripDetails)),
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
    final theme = Theme.of(context);
    final now = DateTime.now();
    final live = trip.liveOn(now);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${trip.fromPlace} → ${trip.toPlace}',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(timingLine(s, trip, fromIndex)),
        const SizedBox(height: 16),
        if (!trip.isVerified) _UnverifiedNotice(trip: trip),
        // Only a driver can say what the vehicle is doing today, so there is
        // no status line on a route somebody else added.
        if (trip.isVerified && trip.runsOn(now))
          _Section(
            title: s.todayStatus,
            child: live == null
                ? Text(s.noStatusToday)
                : LiveStatusLine(status: live, large: true),
          ),
        TripActivitySection(trip: trip, fromIndex: fromIndex),
        _Section(title: s.schedule, child: Text(scheduleLine(s, trip))),
        _Section(
          title: s.stops,
          child: Column(
            children: [
              for (var i = 0; i < trip.stops.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  selected: i == fromIndex,
                  leading: Icon(
                    i == 0
                        ? Icons.trip_origin
                        : i == trip.stops.length - 1
                        ? Icons.place
                        : Icons.more_vert,
                  ),
                  title: Text(trip.stops[i].place),
                  subtitle: _stopSubtitle(trip.stops[i]),
                  trailing: trip.timeAtStop(i) == null
                      ? null
                      : Text(displayTime(trip.timeAtStop(i))),
                ),
            ],
          ),
        ),
        _Section(
          title: s.vehicle,
          child: Text('${vehicleLine(s, trip)}\n${s.seats(trip.seats)}'),
        ),
        _Section(
          title: s.fare,
          child: Text(trip.fare == null ? s.fareNotGiven : '₹${trip.fare}'),
        ),
        if (trip.notes.isNotEmpty)
          _Section(title: s.notes, child: Text(trip.notes)),
        if (trip.isVerified)
          _Section(
            title: s.driver,
            child: Text('${trip.driverName}\n${s.postedByDriver}'),
          )
        else if (trip.operatorName.isNotEmpty)
          _Section(title: s.operatorName, child: Text(trip.operatorName)),
        if (!trip.isVerified && trip.active) _ClaimRoute(trip: trip),
        const SizedBox(height: 8),
        Text(s.timingsMayChange, style: theme.textTheme.bodySmall),
        _ReportProblem(trip: trip),
        _DeleteMyRoute(trip: trip),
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

/// Says plainly that nobody has confirmed this route, and who added it.
class _UnverifiedNotice extends StatelessWidget {
  const _UnverifiedNotice({required this.trip});

  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.help_outline, color: theme.colorScheme.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trip.source == TripSource.admin
                        ? s.addedByUs
                        : s.addedByTraveller,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.unverifiedExplain,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const DriverGate()),
        );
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
              alignment: Alignment.centerLeft,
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
      alignment: Alignment.centerLeft,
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

/// A route you added yourself can be removed again. Shown only to the person
/// who added it, and only for routes no driver has claimed.
class _DeleteMyRoute extends StatefulWidget {
  const _DeleteMyRoute({required this.trip});

  final Trip trip;

  @override
  State<_DeleteMyRoute> createState() => _DeleteMyRouteState();
}

class _DeleteMyRouteState extends State<_DeleteMyRoute> {
  bool _busy = false;

  Future<void> _delete() async {
    final s = S.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.deleteRoute),
        content: Text(s.deleteRouteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.deleteForever),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await TripRepository.instance.delete(widget.trip.id);
      if (!mounted) return;
      showSnack(context, s.routeDeleted);
      Navigator.of(context).pop();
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
    final uid = AuthService.instance.currentUser?.uid;
    final mine = uid != null && uid == widget.trip.driverId;
    if (!mine || widget.trip.isVerified) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.youAddedThis, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: _busy ? null : _delete,
            icon: const Icon(Icons.delete_outline),
            label: Text(s.deleteRoute),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}
