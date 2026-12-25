import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../logic/clock.dart';
import '../../logic/schedule.dart';
import '../../models/live_status.dart';
import '../../models/trip.dart';
import '../../services/trip_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/live_status_view.dart';

/// Opens the "today's status" sheet for one of the driver's trips.
Future<void> showLiveStatusSheet(BuildContext context, Trip trip) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _LiveStatusSheet(trip: trip),
  );
}

class _LiveStatusSheet extends StatefulWidget {
  const _LiveStatusSheet({required this.trip});

  final Trip trip;

  @override
  State<_LiveStatusSheet> createState() => _LiveStatusSheetState();
}

class _LiveStatusSheetState extends State<_LiveStatusSheet> {
  static const List<int> _delays = [10, 15, 30, 45, 60, 90, 120];

  late LiveState _state;
  int _delay = 15;
  String? _newTime;
  final TextEditingController _note = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = widget.trip.liveOn(DateTime.now());
    _state = current?.state ?? LiveState.onTime;
    _delay = current?.delayMin ?? 15;
    _newTime = current?.newTime;
    _note.text = current?.note ?? '';
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _label(S s, LiveState st) {
    return switch (st) {
      LiveState.onTime => s.statusOnTime,
      LiveState.delayed => s.statusDelayed,
      LiveState.cancelled => s.statusCancelled,
      LiveState.rescheduled => s.statusRescheduled,
      LiveState.diverted => s.statusDiverted,
    };
  }

  Future<void> _pickTime() async {
    final m = minutesOf(_newTime ?? widget.trip.timeAtStop(0));
    final picked = await showTimePicker(
      context: context,
      initialTime: m == null
          ? TimeOfDay.now()
          : TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked == null || !mounted) return;
    setState(() => _newTime = hhmm(picked.hour, picked.minute));
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (_state == LiveState.rescheduled && _newTime == null) {
      showSnack(context, s.errNeedNewTime);
      return;
    }
    final status = LiveStatus(
      date: isoDate(DateTime.now()),
      state: _state,
      delayMin: _state == LiveState.delayed ? _delay : null,
      newTime: _state == LiveState.rescheduled ? _newTime : null,
      note: _note.text,
    );
    setState(() => _saving = true);
    try {
      final confirmed = await TripRepository.instance.setLive(
        widget.trip.id,
        status,
      );
      if (!mounted) return;
      showSnack(context, confirmed ? s.statusSaved : s.savedOffline);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.todayStatus, style: theme.textTheme.titleLarge),
            Text('${widget.trip.fromPlace} → ${widget.trip.toPlace}'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final st in LiveState.values)
                  ChoiceChip(
                    avatar: Icon(liveIcon(st), size: 18),
                    label: Text(_label(s, st)),
                    selected: _state == st,
                    onSelected: (_) => setState(() => _state = st),
                  ),
              ],
            ),
            if (_state == LiveState.delayed) ...[
              const SizedBox(height: 16),
              Text(s.howLate, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in _delays)
                    ChoiceChip(
                      label: Text(s.minutes(d)),
                      selected: _delay == d,
                      onSelected: (_) => setState(() => _delay = d),
                    ),
                ],
              ),
            ],
            if (_state == LiveState.rescheduled) ...[
              const SizedBox(height: 16),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(
                    _newTime == null
                        ? s.pickNewTime
                        : s.rescheduledTo(displayTime(_newTime)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: s.noteForTravellers,
                hintText: _state == LiveState.diverted ? s.routeNoteHint : null,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(s.save),
            ),
          ],
        ),
      ),
    );
  }
}
