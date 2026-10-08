import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import 'driver/driver_gate.dart';
import 'home_screen.dart';
import 'traveller/choose_area_screen.dart';

/// Opens on whichever side of the app this phone was last left on.
///
/// A driver is very often a passenger too — they ride other people's
/// vehicles on their days off — so the mode is a preference about which
/// screen to open, never a restriction. Both sides stay one tap apart: the
/// passenger home has a "For drivers" button, and the driver side has a
/// "Search routes" one.
class ModeHome extends StatelessWidget {
  const ModeHome({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppMode>(
      valueListenable: appMode,
      builder: (context, mode, _) => switch (mode) {
        // The district question belongs to the passenger side; a driver who
        // switches over gets asked then.
        AppMode.passenger => const AreaGate(child: HomeScreen()),
        AppMode.driver => const DriverGate(),
      },
    );
  }
}
