import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../models/driver_profile.dart';
import '../../models/trip.dart';
import '../../services/auth_service.dart';
import '../../services/driver_repository.dart';
import '../../services/settings_service.dart';
import '../../services/trip_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/language_toggle.dart';
import '../../widgets/trip_card.dart';
import '../trip_detail_screen.dart';
import 'driver_profile_form.dart';
import 'live_status_sheet.dart';
import 'trip_form_screen.dart';

/// Entry point of the driver side:
/// not signed in -> sign-in; no profile -> registration; else -> My trips.
class DriverGate extends StatefulWidget {
  const DriverGate({super.key});

  @override
  State<DriverGate> createState() => _DriverGateState();
}

class _DriverGateState extends State<DriverGate> {
  // Held in state so rebuilds don't re-subscribe.
  late final Stream<User?> _authStream = AuthService.instance.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _LoadingScaffold();
        }
        final user = snap.data;
        if (user == null) return const _SignInView();
        return _DriverArea(key: ValueKey(user.uid), user: user);
      },
    );
  }
}

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _SignInView extends StatefulWidget {
  const _SignInView();

  @override
  State<_SignInView> createState() => _SignInViewState();
}

class _SignInViewState extends State<_SignInView> {
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await AuthService.instance.signInWithGoogle();
      // On success DriverGate's auth stream switches the screen.
    } catch (e) {
      if (!mounted) return;
      final s = S.of(context);
      showSnack(context, '${s.signInFailed} ${friendlyError(s, e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.signInTitle),
        actions: const [LanguageToggle()],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.signInExplain, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.login),
                label: Text(s.signInWithGoogle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Signed in: registration or the driver's home, depending on the profile.
class _DriverArea extends StatefulWidget {
  const _DriverArea({super.key, required this.user});

  final User user;

  @override
  State<_DriverArea> createState() => _DriverAreaState();
}

class _DriverAreaState extends State<_DriverArea> {
  late final Stream<DriverProfile?> _profileStream =
      DriverRepository.instance.watch(widget.user.uid);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return StreamBuilder<DriverProfile?>(
      stream: _profileStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(
              title: Text(s.driverProfile),
              actions: const [_SignOutButton()],
            ),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  friendlyError(s, snap.error!),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const _LoadingScaffold();
        }
        final profile = snap.data;
        if (profile == null) {
          return Scaffold(
            appBar: AppBar(
              title: Text(s.registerAsDriver),
              actions: const [LanguageToggle(), _SignOutButton()],
            ),
            body: DriverProfileForm(
              uid: widget.user.uid,
              suggestedName: widget.user.displayName ?? '',
              existing: null,
              onSaved: () {}, // the profile stream switches to My trips
            ),
          );
        }
        if (!profile.isActive) {
          return Scaffold(
            appBar: AppBar(
              title: Text(s.driverProfile),
              actions: const [_SignOutButton()],
            ),
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(s.accountBlocked, textAlign: TextAlign.center),
              ),
            ),
          );
        }
        return _DriverHome(profile: profile);
      },
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return IconButton(
      tooltip: s.signOut,
      icon: const Icon(Icons.logout),
      onPressed: () => AuthService.instance.signOut(),
    );
  }
}

/// "My trips": the driver's posted trips, with pause/resume and edit.
class _DriverHome extends StatefulWidget {
  const _DriverHome({required this.profile});

  final DriverProfile profile;

  @override
  State<_DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<_DriverHome> {
  late final Stream<List<Trip>> _tripsStream =
      TripRepository.instance.watchMine(widget.profile.uid);

  void _openForm({Trip? existing}) {
    // Stops are pre-filled with the driver's district, so ask for it first.
    if (!widget.profile.area.isComplete) {
      showSnack(context, S.of(context).addAreaBanner);
      _editProfile();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TripFormScreen(driver: widget.profile, existing: existing),
      ),
    );
  }

  void _editProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => Scaffold(
          appBar: AppBar(title: Text(S.of(routeContext).driverProfile)),
          body: DriverProfileForm(
            uid: widget.profile.uid,
            suggestedName: widget.profile.name,
            existing: widget.profile,
            onSaved: () => Navigator.of(routeContext).pop(),
          ),
        ),
      ),
    );
  }

  Future<void> _setActive(Trip trip, bool active) async {
    try {
      await TripRepository.instance.setActive(trip.id, active);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(S.of(context), e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.myTrips),
        actions: [
          const LanguageToggle(),
          // A driver travels as a passenger too, so the way back to search
          // is on this screen rather than only in the About menu.
          IconButton(
            tooltip: s.searchRoutes,
            icon: const Icon(Icons.search),
            onPressed: () => SettingsService.saveMode(AppMode.passenger),
          ),
          IconButton(
            tooltip: s.driverProfile,
            icon: const Icon(Icons.badge_outlined),
            onPressed: _editProfile,
          ),
          const _SignOutButton(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: Text(s.postTrip),
      ),
      body: Column(
        children: [
          if (!widget.profile.area.isComplete)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                leading: const Icon(Icons.map_outlined),
                title: Text(s.addAreaBanner),
                trailing: TextButton(
                  onPressed: _editProfile,
                  child: Text(s.addNow),
                ),
              ),
            ),
          Expanded(child: _tripList(s)),
        ],
      ),
    );
  }

  Widget _tripList(S s) {
    return StreamBuilder<List<Trip>>(
      stream: _tripsStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text(friendlyError(s, snap.error!)));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final trips = snap.data!;
        if (trips.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(s.noTripsYet, textAlign: TextAlign.center),
            ),
          );
        }
        final now = DateTime.now();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            for (final trip in trips)
              TripCard(
                trip: trip,
                fromIndex: -1,
                onTap: () => _openForm(existing: trip),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(trip.active ? s.active : s.paused),
                    Switch(
                      value: trip.active,
                      onChanged: (v) => unawaited(_setActive(trip, v)),
                    ),
                  ],
                ),
                footer: (trip.active && trip.runsOn(now))
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () =>
                                  showLiveStatusSheet(context, trip),
                              icon: const Icon(Icons.campaign_outlined),
                              label: Text(s.updateStatus),
                            ),
                            // Reports, joins and fares from travellers.
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TripDetailScreen(trip: trip),
                                ),
                              ),
                              icon: const Icon(Icons.groups_outlined),
                              label: Text(s.travellersToday),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
          ],
        );
      },
    );
  }
}
