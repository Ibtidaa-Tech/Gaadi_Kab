import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings.dart';
import '../../logic/place_key.dart';
import '../../logic/clock.dart';
import '../../logic/schedule.dart';
import '../../models/area.dart';
import '../../models/driver_profile.dart';
import '../../models/trip.dart';
import '../../models/trip_author.dart';
import '../../services/trip_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/area_picker.dart';
import '../../widgets/place_field.dart';

/// Max stops per trip. Must match `stops.size() <= 12` in firestore.rules.
const int kMaxStops = 12;

/// Controllers for one stop row.
class _StopFields {
  _StopFields({
    String place = '',
    String spot = '',
    this.time,
    this.area = Area.empty,
  }) : place = TextEditingController(text: place),
       spot = TextEditingController(text: spot);

  final TextEditingController place;
  final TextEditingController spot;
  String? time; // 'HH:mm'
  Area area; // state + district of this stop

  void dispose() {
    place.dispose();
    spot.dispose();
  }
}

/// Post a new trip, edit an existing one, or claim an unverified route
/// somebody added for this driver's vehicle.
///
/// Claiming is deliberately not an edit of the other listing: the driver
/// posts their **own** trip, pre-filled from the route so they only have to
/// correct it, and the unverified one is hidden afterwards. That way nobody
/// takes over somebody else's document, and the driver has read every field
/// before it carries their name.
class TripFormScreen extends StatefulWidget {
  const TripFormScreen({
    super.key,
    required this.driver,
    this.existing,
    this.claiming,
  }) : assert(
         existing == null || claiming == null,
         'A form either edits a trip or claims a route, never both.',
       );

  final DriverProfile driver;
  final Trip? existing;

  /// An unverified route to copy the fields from and hide once saved.
  final Trip? claiming;

  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final List<_StopFields> _stops = [];
  final _fare = TextEditingController();
  final _notes = TextEditingController();

  ScheduleKind _kind = ScheduleKind.daily;
  final Set<int> _days = {1, 2, 3, 4, 5, 6, 7};
  String? _date;
  TimingKind _timing = TimingKind.fixed;
  String? _windowStart;
  String? _windowEnd;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final home = widget.driver.area;
    // Either source fills the form the same way; what differs is whether
    // saving updates that trip (existing) or creates a new one (claiming).
    final source = widget.existing ?? widget.claiming;
    final draft = source?.toDraft();
    if (draft == null || draft.stops.length < 2) {
      _stops.addAll([_StopFields(area: home), _StopFields(area: home)]);
      return;
    }
    for (final st in draft.stops) {
      _stops.add(
        _StopFields(
          place: st.place,
          spot: st.spot,
          time: st.time,
          // Trips from round 1 have no district: start from the driver's.
          area: st.area.isComplete ? st.area : home,
        ),
      );
    }
    // Older data may hold the departure time only in departTime.
    _stops.first.time ??= source?.departTime;
    _kind = draft.scheduleKind;
    _days
      ..clear()
      ..addAll(draft.days);
    _date = draft.date;
    _timing = draft.timing;
    _windowStart = draft.windowStart;
    _windowEnd = draft.windowEnd;
    _fare.text = draft.fare?.toString() ?? '';
    _notes.text = draft.notes;
  }

  @override
  void dispose() {
    for (final st in _stops) {
      st.dispose();
    }
    _fare.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _addStop() {
    if (_stops.length >= kMaxStops) return;
    // A new middle stop starts in the same district as the stop before it.
    final area = _stops[_stops.length - 2].area;
    setState(() => _stops.insert(_stops.length - 1, _StopFields(area: area)));
  }

  Future<void> _pickArea(_StopFields st) async {
    final picked = await AreaPickerPage.open(context, st.area, st.place.text);
    if (picked == null || !mounted) return;
    setState(() => st.area = picked);
  }

  void _removeStop(int i) {
    if (i == 0 || i == _stops.length - 1) return; // start and end stay
    final removed = _stops[i];
    setState(() => _stops.removeAt(i));
    // Dispose after the frame, once its text fields are gone.
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  Future<String?> _pickTime(String? current) async {
    final m = minutesOf(current);
    final picked = await showTimePicker(
      context: context,
      initialTime: m == null
          ? const TimeOfDay(hour: 7, minute: 0)
          : TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked == null) return null;
    return hhmm(picked.hour, picked.minute);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = isoDate(picked));
  }

  /// Checks the parts a TextFormField validator can't see.
  String? _extraError(S s) {
    if (placeKey(_stops.first.place.text) == placeKey(_stops.last.place.text)) {
      return s.errSamePlace;
    }
    if (_kind == ScheduleKind.daily && _days.isEmpty) return s.errNeedDays;
    if (_kind == ScheduleKind.once && _date == null) return s.errNeedDate;
    if (_timing == TimingKind.fixed && _stops.first.time == null) {
      return s.errNeedDeparture;
    }
    if (_timing == TimingKind.whenFull &&
        (_windowStart == null || _windowEnd == null)) {
      return s.errNeedWindow;
    }
    for (final st in _stops) {
      if (!st.area.isComplete) {
        return '${s.chooseDistrict}: ${st.place.text.trim()}';
      }
    }
    return null;
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final extra = _extraError(s);
    if (extra != null) {
      showSnack(context, extra);
      return;
    }
    final fareText = _fare.text.trim();
    final draft = TripDraft(
      stops: [
        for (final st in _stops)
          Stop(
            place: st.place.text,
            spot: st.spot.text,
            time: st.time,
            area: st.area,
          ),
      ],
      scheduleKind: _kind,
      days: _days.toList(),
      date: _date,
      timing: _timing,
      windowStart: _windowStart,
      windowEnd: _windowEnd,
      fare: fareText.isEmpty ? null : int.parse(fareText),
      notes: _notes.text,
    );
    setState(() => _saving = true);
    try {
      final existing = widget.existing;
      final author = TripAuthor.driver(widget.driver);
      final String message;
      if (existing != null) {
        final confirmed = await TripRepository.instance.update(
          existing.id,
          draft,
          author,
        );
        message = confirmed ? s.tripSaved : s.savedOffline;
      } else {
        final result = await TripRepository.instance.create(draft, author);
        message = await _afterCreate(s, result);
      }
      if (!mounted) return;
      showSnack(context, message);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// After a new trip is saved: nothing more for an ordinary posting, and
  /// for a claim, hide the unverified route this one replaces.
  ///
  /// The claim is only attempted when the server confirmed the new trip:
  /// firestore.rules reads that trip to check the driver owns it and that it
  /// starts and ends in the same places, which it cannot do while the write
  /// is still queued on the phone. If the claim fails for any reason the
  /// driver still has their trip, and is told the old listing is still there.
  Future<String> _afterCreate(S s, ({bool confirmed, String id}) result) async {
    final claiming = widget.claiming;
    if (claiming == null) {
      return result.confirmed ? s.tripSaved : s.savedOffline;
    }
    if (!result.confirmed) return s.claimOldStays;
    try {
      await TripRepository.instance.claimUnverified(
        unverifiedTripId: claiming.id,
        myTripId: result.id,
        myUid: widget.driver.uid,
      );
      return s.claimDone;
    } catch (_) {
      // Most likely the driver changed the first or last place, so the rule
      // no longer matches. Their own trip is saved either way.
      return s.claimOldStays;
    }
  }

  String _stopLabel(S s, int i) {
    if (i == 0) return s.startPlace;
    if (i == _stops.length - 1) return s.endPlace;
    return s.stopN(i);
  }

  Widget _timeButton({
    required String label,
    required String? value,
    required ValueChanged<String> onPicked,
  }) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.schedule),
      label: Text(value == null ? label : '$label: ${displayTime(value)}'),
      onPressed: () async {
        final t = await _pickTime(value);
        if (t != null && mounted) setState(() => onPicked(t));
      },
    );
  }

  Widget _stopCard(S s, int i) {
    final st = _stops[i];
    final isMiddle = i > 0 && i < _stops.length - 1;
    return Card(
      key: ObjectKey(st),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _stopLabel(s, i),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                if (isMiddle)
                  IconButton(
                    tooltip: s.removeStop,
                    icon: const Icon(Icons.close),
                    onPressed: () => _removeStop(i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            PlaceField(
              controller: st.place,
              labelText: s.placeHint,
              maxLength: 60,
              validator: (v) =>
                  placeKey(v ?? '').isEmpty ? s.fieldRequired : null,
              // Picking a suggestion also sets this stop's district.
              onSelected: (o) {
                if (o.area.isComplete) setState(() => st.area = o.area);
              },
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _pickArea(st),
                icon: Icon(
                  Icons.map_outlined,
                  color: st.area.isComplete
                      ? null
                      : Theme.of(context).colorScheme.error,
                ),
                label: Text(
                  st.area.isComplete
                      ? s.districtButton(st.area.label)
                      : s.chooseDistrict,
                ),
              ),
            ),
            TextFormField(
              controller: st.spot,
              decoration: InputDecoration(
                labelText: '${s.spot} (${s.optional})',
                hintText: s.spotHint,
              ),
              maxLength: 60,
            ),
            if (_timing == TimingKind.fixed)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _timeButton(
                  label: i == 0 ? s.departureTime : s.timeAtStop,
                  value: st.time,
                  onPicked: (t) => st.time = t,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing != null
              ? s.editTrip
              : widget.claiming != null
              ? s.claimRouteTitle
              : s.postTrip,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Claiming: every field below is somebody else's guess until
              // the driver corrects it, so say so before they read any of it.
              if (widget.claiming != null) ...[
                Card(
                  margin: EdgeInsets.zero,
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      s.claimRouteExplain,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(s.timing, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<TimingKind>(
                segments: [
                  ButtonSegment(
                    value: TimingKind.fixed,
                    label: Text(s.fixedTime),
                  ),
                  ButtonSegment(
                    value: TimingKind.whenFull,
                    label: Text(s.whenFull),
                  ),
                ],
                selected: {_timing},
                onSelectionChanged: (sel) =>
                    setState(() => _timing = sel.first),
              ),
              if (_timing == TimingKind.whenFull) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _timeButton(
                      label: s.windowFrom,
                      value: _windowStart,
                      onPicked: (t) => _windowStart = t,
                    ),
                    _timeButton(
                      label: s.windowTo,
                      value: _windowEnd,
                      onPicked: (t) => _windowEnd = t,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text(s.route, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (var i = 0; i < _stops.length; i++) _stopCard(s, i),
              if (_stops.length < kMaxStops)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _addStop,
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: Text(s.addStop),
                  ),
                ),
              const SizedBox(height: 24),
              Text(s.howOften, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<ScheduleKind>(
                segments: [
                  ButtonSegment(
                    value: ScheduleKind.daily,
                    label: Text(s.dailyRoute),
                  ),
                  ButtonSegment(
                    value: ScheduleKind.once,
                    label: Text(s.oneTrip),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (sel) => setState(() => _kind = sel.first),
              ),
              const SizedBox(height: 8),
              if (_kind == ScheduleKind.daily)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      FilterChip(
                        label: Text(s.weekdaysShort[d - 1]),
                        selected: _days.contains(d),
                        onSelected: (on) => setState(() {
                          if (on) {
                            _days.add(d);
                          } else {
                            _days.remove(d);
                          }
                        }),
                      ),
                  ],
                )
              else
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event),
                    label: Text(
                      _date == null ? s.pickDate : displayDate(_date),
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _fare,
                decoration: InputDecoration(
                  labelText: '${s.fare} (${s.optional})',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  final n = int.tryParse(t);
                  return (n == null || n > 20000) ? s.errInvalidFare : null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notes,
                decoration: InputDecoration(
                  labelText: '${s.notes} (${s.optional})',
                  hintText: s.notesHint,
                ),
                maxLength: 200,
                maxLines: 2,
              ),
              const SizedBox(height: 16),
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
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
