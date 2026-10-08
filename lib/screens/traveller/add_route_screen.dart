import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings.dart';
import '../../logic/place_key.dart';
import '../../logic/schedule.dart';
import '../../models/area.dart';
import '../../models/trip.dart';
import '../../models/trip_author.dart';
import '../../models/vehicle_type.dart';
import '../../services/admin_service.dart';
import '../../services/trip_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/area_picker.dart';
import '../../widgets/place_field.dart';
import '../../widgets/sign_in_prompt.dart';

/// Lets a traveller add a route they know about, so the app is not empty on
/// routes where no driver has signed up yet.
///
/// Deliberately simpler than the driver's own form: two stops, no live
/// status, no vehicle number. Those belong to the driver, and this entry is
/// shown as unverified until a driver posts the route themselves.
class AddRouteScreen extends StatefulWidget {
  const AddRouteScreen({super.key, this.fromPlace = '', this.toPlace = ''});

  /// Pre-filled from whatever the traveller just searched for.
  final String fromPlace;
  final String toPlace;

  /// Opens the screen, asking the person to sign in first.
  /// Returns true if a route was added.
  static Future<bool> open(
    BuildContext context, {
    String fromPlace = '',
    String toPlace = '',
  }) async {
    final user = await ensureSignedIn(context);
    if (user == null || !context.mounted) return false;
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            AddRouteScreen(fromPlace: fromPlace, toPlace: toPlace),
      ),
    );
    return added ?? false;
  }

  @override
  State<AddRouteScreen> createState() => _AddRouteScreenState();
}

class _AddRouteScreenState extends State<AddRouteScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _from = TextEditingController(
    text: widget.fromPlace,
  );
  late final TextEditingController _to = TextEditingController(
    text: widget.toPlace,
  );
  final _operator = TextEditingController();
  final _fare = TextEditingController();
  final _notes = TextEditingController();

  Area _fromArea = Area.empty;
  Area _toArea = Area.empty;
  VehicleType _vehicle = VehicleType.bus;
  ScheduleKind _kind = ScheduleKind.daily;
  final Set<int> _days = {1, 2, 3, 4, 5, 6, 7};
  String? _date;
  TimingKind _timing = TimingKind.fixed;
  String? _departTime;
  String? _windowStart;
  String? _windowEnd;
  bool _saving = false;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _operator.dispose();
    _fare.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<String?> _pickTime(String? current) async {
    final m = minutesOf(current);
    final picked = await showTimePicker(
      context: context,
      initialTime: m == null
          ? const TimeOfDay(hour: 7, minute: 0)
          : TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    return picked == null ? null : hhmm(picked.hour, picked.minute);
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

  Future<void> _pickArea(bool isFrom) async {
    final current = isFrom ? _fromArea : _toArea;
    final place = (isFrom ? _from : _to).text;
    final picked = await AreaPickerPage.open(context, current, place);
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _fromArea = picked;
      } else {
        _toArea = picked;
      }
    });
  }

  /// Checks the parts a TextFormField validator cannot see.
  String? _extraError(S s) {
    if (placeKey(_from.text) == placeKey(_to.text)) return s.errSamePlace;
    if (!_fromArea.isComplete) {
      return '${s.chooseDistrict}: ${_from.text.trim()}';
    }
    if (!_toArea.isComplete) return '${s.chooseDistrict}: ${_to.text.trim()}';
    if (_kind == ScheduleKind.daily && _days.isEmpty) return s.errNeedDays;
    if (_kind == ScheduleKind.once && _date == null) return s.errNeedDate;
    if (_timing == TimingKind.fixed && _departTime == null) {
      return s.errNeedDeparture;
    }
    if (_timing == TimingKind.whenFull &&
        (_windowStart == null || _windowEnd == null)) {
      return s.errNeedWindow;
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
    final user = await ensureSignedIn(context);
    if (user == null || !mounted) return;

    final fareText = _fare.text.trim();
    final draft = TripDraft(
      stops: [
        Stop(
          place: _from.text,
          time: _timing == TimingKind.fixed ? _departTime : null,
          area: _fromArea,
        ),
        Stop(place: _to.text, area: _toArea),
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
      final author = TripAuthor.community(
        uid: user.uid,
        isAdmin: await AdminService.instance.isAdmin(),
        vehicleType: _vehicle,
        operatorName: _operator.text.trim(),
      );
      final result = await TripRepository.instance.create(draft, author);
      if (!mounted) return;
      showSnack(context, result.confirmed ? s.routeAdded : s.savedOffline);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _timeButton(String label, String? value, ValueChanged<String> onPicked) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.schedule),
      label: Text(value == null ? label : '$label: ${displayTime(value)}'),
      onPressed: () async {
        final t = await _pickTime(value);
        if (t != null && mounted) setState(() => onPicked(t));
      },
    );
  }

  Widget _placeBlock(S s, bool isFrom) {
    final area = isFrom ? _fromArea : _toArea;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlaceField(
          controller: isFrom ? _from : _to,
          labelText: isFrom ? s.from : s.to,
          hintText: s.placeHint,
          prefixIcon: Icon(isFrom ? Icons.trip_origin : Icons.place),
          maxLength: 60,
          validator: (v) => placeKey(v ?? '').isEmpty ? s.fieldRequired : null,
          onSelected: (o) {
            if (!o.area.isComplete) return;
            setState(() {
              if (isFrom) {
                _fromArea = o.area;
              } else {
                _toArea = o.area;
              }
            });
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _pickArea(isFrom),
            icon: Icon(
              Icons.map_outlined,
              color: area.isComplete ? null : Theme.of(context).colorScheme.error,
            ),
            label: Text(
              area.isComplete ? s.districtButton(area.label) : s.chooseDistrict,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.addRouteTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(s.addRouteIntro),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.report_gmailerrorred_outlined,
                    size: 20,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.addRouteHonesty,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(s.route, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              _placeBlock(s, true),
              const SizedBox(height: 8),
              _placeBlock(s, false),
              const SizedBox(height: 16),
              Text(s.timing, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<TimingKind>(
                segments: [
                  ButtonSegment(value: TimingKind.fixed, label: Text(s.fixedTime)),
                  ButtonSegment(
                    value: TimingKind.whenFull,
                    label: Text(s.whenFull),
                  ),
                ],
                selected: {_timing},
                onSelectionChanged: (sel) => setState(() => _timing = sel.first),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: _timing == TimingKind.fixed
                    ? _timeButton(
                        s.departureTime,
                        _departTime,
                        (t) => _departTime = t,
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _timeButton(
                            s.windowFrom,
                            _windowStart,
                            (t) => _windowStart = t,
                          ),
                          _timeButton(
                            s.windowTo,
                            _windowEnd,
                            (t) => _windowEnd = t,
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 20),
              Text(s.howOften, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              SegmentedButton<ScheduleKind>(
                segments: [
                  ButtonSegment(
                    value: ScheduleKind.daily,
                    label: Text(s.dailyRoute),
                  ),
                  ButtonSegment(value: ScheduleKind.once, label: Text(s.oneTrip)),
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
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event),
                    label: Text(_date == null ? s.pickDate : displayDate(_date)),
                  ),
                ),
              const SizedBox(height: 20),
              DropdownButtonFormField<VehicleType>(
                initialValue: _vehicle,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.vehicleKind),
                items: [
                  for (final t in VehicleType.values)
                    DropdownMenuItem<VehicleType>(
                      value: t,
                      child: Text(t.label(s), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (t) {
                  if (t != null) setState(() => _vehicle = t);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _operator,
                decoration: InputDecoration(
                  labelText: '${s.operatorName} (${s.optional})',
                  hintText: s.operatorHint,
                ),
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
              ),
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
