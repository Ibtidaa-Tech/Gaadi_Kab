import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../models/area.dart';
import '../../services/settings_service.dart';
import '../../widgets/area_picker.dart';

/// Asked once, after the documents are accepted: which district's routes
/// should the home screen list?
///
/// Skippable on purpose. Searching From → To never needed an account or a
/// location, and a second wall in front of the app would undo that. Skipping
/// is remembered, and the home screen keeps a chip for choosing later.
class ChooseAreaScreen extends StatefulWidget {
  const ChooseAreaScreen({super.key, required this.onDone});

  /// Called once the person has chosen or skipped. The caller shows the home
  /// screen; this widget does not navigate.
  final VoidCallback onDone;

  @override
  State<ChooseAreaScreen> createState() => _ChooseAreaScreenState();
}

class _ChooseAreaScreenState extends State<ChooseAreaScreen> {
  Area _area = Area.empty;
  bool _busy = false;

  Future<void> _pick() async {
    final picked = await AreaPickerPage.open(context, _area, '');
    if (picked == null || !mounted) return;
    setState(() => _area = picked);
  }

  Future<void> _save() async {
    if (!_area.isComplete || _busy) return;
    setState(() => _busy = true);
    await SettingsService.saveHomeArea(_area);
    if (!mounted) return;
    widget.onDone();
  }

  Future<void> _skip() async {
    if (_busy) return;
    setState(() => _busy = true);
    await SettingsService.skipHomeArea();
    if (!mounted) return;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(
                Icons.place_outlined,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                s.chooseAreaTitle,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                s.chooseAreaWhy,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.map_outlined),
                label: Text(
                  _area.isComplete ? _area.label : s.chooseStateDistrict,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: (_area.isComplete && !_busy) ? _save : null,
                child: Text(s.chooseAreaSave),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _busy ? null : _skip,
                child: Text(s.chooseAreaSkip),
              ),
              const SizedBox(height: 8),
              Text(
                s.chooseAreaPrivate,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows [ChooseAreaScreen] once, then the app.
class AreaGate extends StatefulWidget {
  const AreaGate({super.key, required this.child});

  final Widget child;

  @override
  State<AreaGate> createState() => _AreaGateState();
}

class _AreaGateState extends State<AreaGate> {
  late Future<bool> _asked = SettingsService.homeAreaAsked();

  /// A block body, not `setState(() => _asked = ...)`. An arrow body returns
  /// the value it assigns — here a Future — and setState rejects a callback
  /// that returns one. That is the bug that stopped the consent screen
  /// working in 0.4.1, and the assignment here has exactly the same shape.
  void _done() {
    setState(() {
      _asked = Future<bool>.value(true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _asked,
      builder: (context, snap) {
        // No spinner: this is one preferences read, and a flash of a loading
        // screen right after the consent screen looks broken.
        if (!snap.hasData) return const SizedBox.shrink();
        if (snap.data == true) return widget.child;
        return ChooseAreaScreen(onDone: _done);
      },
    );
  }
}
