import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../kit/brand.dart';
import '../../kit/widgets.dart';
import '../../l10n/strings.dart';
import '../../logic/clock.dart';
import '../../logic/schedule.dart';
import '../../engine/sound.dart';
import '../../models/area.dart';
import '../../models/place_suggestion.dart';
import '../../models/trip.dart';
import '../../models/trip_author.dart';
import '../../models/trip_source.dart';
import '../../models/vehicle_type.dart';
import '../../services/admin_service.dart';
import '../../services/trip_repository.dart';
import '../../state.dart';
import '../../ui/errors.dart';
import '../../widgets/area_picker.dart';
import '../../widgets/place_field.dart';
import '../../widgets/sign_in_prompt.dart';
import '../common.dart';

class _StopBox {
  _StopBox({
    String place = '',
    String spot = '',
    this.time,
    this.area = Area.empty,
  }) : place = TextEditingController(text: place),
       spot = TextEditingController(text: spot);
  final TextEditingController place, spot;
  String? time;
  Area area;
  void dispose() {
    place.dispose();
    spot.dispose();
  }
}

/// Add a route you know, or change one you added.
class AddRouteScreen extends StatefulWidget {
  const AddRouteScreen({
    super.key,
    this.fromPlace = '',
    this.toPlace = '',
    this.existing,
  });

  /// Filled in from whatever the person just searched for.
  final String fromPlace, toPlace;
  final Trip? existing;

  /// Asks the person to sign in first. True when a route was added.
  static Future<bool> open(
    BuildContext context, {
    String fromPlace = '',
    String toPlace = '',
  }) async {
    final User? u = await ensureSignedIn(context);
    if (u == null || !context.mounted) return false;
    return await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) =>
                AddRouteScreen(fromPlace: fromPlace, toPlace: toPlace),
          ),
        ) ??
        false;
  }

  static Future<void> edit(BuildContext context, Trip trip) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => AddRouteScreen(existing: trip)),
      );

  @override
  State<AddRouteScreen> createState() => _AddRouteScreenState();
}

class _AddRouteScreenState extends State<AddRouteScreen> {
  static const int _maxStops = 12, _maxTimes = 12;
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final List<_StopBox> _stops = <_StopBox>[];
  final TextEditingController _operator = TextEditingController(),
      _local = TextEditingController(),
      _fare = TextEditingController(),
      _notes = TextEditingController(),
      _every = TextEditingController();
  VehicleType _vehicle = VehicleType.bus;
  ScheduleKind _kind = ScheduleKind.daily;
  Set<int> _days = <int>{1, 2, 3, 4, 5, 6, 7};
  String? _date, _windowStart, _windowEnd;
  TimingKind _timing = TimingKind.fixed;

  /// More departures of the same route on the same day. Each becomes its own
  /// entry, with every stop moved by the same number of minutes.
  final List<String> _also = <String>[];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final Trip? t = widget.existing;
    if (t == null) {
      _stops.addAll(<_StopBox>[
        _StopBox(place: widget.fromPlace, area: gt.area),
        _StopBox(place: widget.toPlace, area: gt.area),
      ]);
      return;
    }
    for (int i = 0; i < t.stops.length; i++) {
      final Stop s = t.stops[i];
      _stops.add(
        _StopBox(
          place: s.place,
          spot: s.spot,
          time: t.timeAtStop(i),
          area: s.area,
        ),
      );
    }
    _vehicle = t.vehicleType;
    _local.text = t.vehicleLocalName;
    _operator.text = t.operatorName;
    _fare.text = t.fare?.toString() ?? '';
    _notes.text = t.notes;
    _every.text = t.everyMin?.toString() ?? '';
    _kind = t.scheduleKind;
    if (t.days.isNotEmpty) _days = t.days.toSet();
    _date = t.date;
    _timing = t.timing;
    _windowStart = t.windowStart;
    _windowEnd = t.windowEnd;
  }

  @override
  void dispose() {
    for (final _StopBox s in _stops) {
      s.dispose();
    }
    for (final TextEditingController c in <TextEditingController>[
      _operator,
      _local,
      _fare,
      _notes,
      _every,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<String?> _pickTime(String? now) async {
    final int m = minutesOf(now) ?? 7 * 60;
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    return t == null ? null : hhmm(t.hour, t.minute);
  }

  Future<void> _pickDate() async {
    final DateTime n = DateTime.now();
    final DateTime today = DateTime(n.year, n.month, n.day);
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
    );
    if (d != null && mounted) setState(() => _date = isoDate(d));
  }

  /// What the text boxes cannot check themselves.
  String? _problem(S s) {
    if (samePlace(_stops.first.place.text, _stops.last.place.text))
      return s.errSamePlace;
    for (final _StopBox b in _stops) {
      if (!b.area.isComplete)
        return '${s.chooseDistrict}: ${b.place.text.trim()}';
    }
    if (_timing == TimingKind.fixed && _stops.first.time == null)
      return s.errNeedDeparture;
    if (_timing != TimingKind.fixed) {
      final int? a = minutesOf(_windowStart), b = minutesOf(_windowEnd);
      if (a == null || b == null) return s.errNeedWindow;
      if (b <= a)
        return tr(
          'The last time must be after the first.',
          'आखिरी समय पहले समय के बाद होना चाहिए।',
          'آخری وقت پہلے وقت کے بعد ہونا چاہیے۔',
        );
    }
    if (_kind == ScheduleKind.daily && _days.isEmpty) return s.errNeedDays;
    if (_kind == ScheduleKind.once && _date == null) return s.errNeedDate;
    return null;
  }

  TripDraft _draft(int shift) {
    String? moved(String? t) {
      final int? m = minutesOf(t);
      if (m == null) return null;
      final int x = (m + shift) % 1440;
      return hhmm(x ~/ 60, x % 60);
    }

    return TripDraft(
      stops: <Stop>[
        for (final _StopBox b in _stops)
          Stop(
            place: b.place.text,
            spot: b.spot.text,
            time: moved(b.time),
            area: b.area,
          ),
      ],
      scheduleKind: _kind,
      days: _days.toList(),
      date: _date,
      timing: _timing,
      windowStart: _windowStart,
      windowEnd: _windowEnd,
      everyMin: int.tryParse(_every.text.trim()),
      fare: int.tryParse(_fare.text.trim()),
      notes: _notes.text,
    );
  }

  Future<void> _save() async {
    final S s = S.of(context);
    if (!(_form.currentState?.validate() ?? false)) {
      showSnack(
        context,
        tr(
          'Some boxes need a look.',
          'कुछ जगह जानकारी बाकी है।',
          'کچھ جگہ معلومات باقی ہے۔',
        ),
      );
      return;
    }
    final String? problem = _problem(s);
    if (problem != null) {
      showSnack(context, problem);
      return;
    }
    final User? user = await ensureSignedIn(context);
    if (user == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final Trip? old = widget.existing;
      final TripAuthor who = TripAuthor.community(
        uid: old?.driverId ?? user.uid,
        isAdmin: old == null
            ? await AdminService.instance.isAdmin()
            : old.source == TripSource.admin,
        vehicleType: _vehicle,
        vehicleLocalName: _local.text.trim(),
        operatorName: _operator.text.trim(),
      );
      bool sent = true;
      if (old != null) {
        sent = await TripRepository.instance.update(old.id, _draft(0), who);
      } else {
        final int first = minutesOf(_stops.first.time) ?? 0;
        for (final int shift in <int>[
          0,
          if (_timing == TimingKind.fixed)
            for (final String t in _also) minutesOf(t)! - first,
        ]) {
          sent =
              (await TripRepository.instance.create(
                _draft(shift),
                who,
              )).confirmed &&
              sent;
        }
      }
      if (!mounted) return;
      if (!gt.area.isComplete) gt.setPlace(area: _stops.first.area);
      showSnack(
        context,
        !sent
            ? s.savedOffline
            : old == null
            ? s.routeAdded
            : s.tripSaved,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _timeButton(String label, String? value, ValueChanged<String> set) =>
      OutlinedButton.icon(
        icon: const Icon(Icons.schedule, size: 20),
        label: Text(value == null ? label : '$label: ${displayTime(value)}'),
        onPressed: () async {
          final String? t = await _pickTime(value);
          if (t != null && mounted) setState(() => set(t));
        },
      );

  Widget _stop(S s, int i) {
    final _StopBox b = _stops[i];
    final bool first = i == 0, last = i == _stops.length - 1;
    return Padding(
      key: ObjectKey(b),
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: PlaceField(
                    controller: b.place,
                    labelText: first
                        ? s.from
                        : last
                        ? s.to
                        : s.stopN(i),
                    hintText: s.placeHint,
                    prefixIcon: Icon(
                      first
                          ? Icons.trip_origin
                          : last
                          ? Icons.place
                          : Icons.more_vert,
                    ),
                    maxLength: 60,
                    validator: (String? v) =>
                        bonesOf(v ?? '').isEmpty ? s.fieldRequired : null,
                    onSelected: (PlaceSuggestion o) {
                      if (o.area.isComplete) setState(() => b.area = o.area);
                    },
                  ),
                ),
                if (!first && !last)
                  IconButton(
                    tooltip: s.removeStop,
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      setState(() => _stops.removeAt(i));
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => b.dispose(),
                      );
                    },
                  ),
              ],
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                TextButton.icon(
                  icon: Icon(
                    Icons.map_outlined,
                    size: 20,
                    color: b.area.isComplete
                        ? null
                        : Theme.of(context).colorScheme.error,
                  ),
                  label: Text(
                    b.area.isComplete ? b.area.label : s.chooseDistrict,
                  ),
                  onPressed: () async {
                    final Area? a = await AreaPickerPage.open(
                      context,
                      b.area,
                      b.place.text,
                    );
                    if (a != null && mounted) setState(() => b.area = a);
                  },
                ),
                if (_timing == TimingKind.fixed)
                  _timeButton(
                    first ? s.departureTime : '${s.timeAtStop} (${s.optional})',
                    b.time,
                    (String t) => b.time = t,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    final bool isNew = widget.existing == null;
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? s.addRouteTitle : s.editTrip)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: <Widget>[
              if (isNew) ...<Widget>[
                Note(s.addRouteIntro),
                const SizedBox(height: 8),
                Note(
                  s.addRouteHonesty,
                  icon: Icons.report_gmailerrorred_outlined,
                  warn: true,
                ),
              ],
              SectionTitle(s.vehicleKind),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final VehicleType v in VehicleType.values)
                    FilterChip(
                      avatar: Icon(v.icon, size: 18),
                      label: Text(v.label(s)),
                      selected: _vehicle == v,
                      onSelected: (_) => setState(() => _vehicle = v),
                    ),
                ],
              ),
              SectionTitle(s.timing),
              Pick<TimingKind>(
                value: _timing,
                options: <TimingKind, String>{
                  TimingKind.fixed: s.fixedTime,
                  TimingKind.frequent: tr(
                    'Every few min',
                    'थोड़ी-थोड़ी देर में',
                    'تھوڑی تھوڑی دیر میں',
                  ),
                  TimingKind.whenFull: s.whenFull,
                },
                onChanged: (TimingKind v) => setState(() => _timing = v),
              ),
              if (_timing != TimingKind.fixed) ...<Widget>[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _timeButton(
                      tr('First', 'पहली', 'پہلی'),
                      _windowStart,
                      (String t) => _windowStart = t,
                    ),
                    _timeButton(
                      tr('Last', 'आखिरी', 'آخری'),
                      _windowEnd,
                      (String t) => _windowEnd = t,
                    ),
                  ],
                ),
              ],
              if (_timing == TimingKind.frequent) ...<Widget>[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _every,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: tr(
                      'Minutes between two vehicles',
                      'दो गाड़ियों के बीच मिनट',
                      'دو گاڑیوں کے بیچ منٹ',
                    ),
                  ),
                  validator: (String? v) {
                    final int? n = int.tryParse((v ?? '').trim());
                    return n == null || n < 1 || n > 240
                        ? tr(
                            'Enter 1 to 240',
                            '1 से 240 डालें',
                            '1 سے 240 ڈالیں',
                          )
                        : null;
                  },
                ),
              ],
              SectionTitle(s.route),
              for (int i = 0; i < _stops.length; i++) _stop(s, i),
              if (_stops.length < _maxStops)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => setState(
                      () => _stops.insert(
                        _stops.length - 1,
                        _StopBox(area: _stops[_stops.length - 2].area),
                      ),
                    ),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: Text(s.addStop),
                  ),
                ),
              if (isNew &&
                  _timing == TimingKind.fixed &&
                  _stops.first.time != null) ...<Widget>[
                SectionTitle(
                  tr(
                    'Other times on the same day',
                    'उसी दिन के दूसरे समय',
                    'اسی دن کے دوسرے وقت',
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final String t in _also)
                      InputChip(
                        label: Text(displayTime(t)),
                        onDeleted: () => setState(() => _also.remove(t)),
                      ),
                    if (_also.length < _maxTimes)
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 18),
                        label: Text(
                          tr('Add a time', 'समय जोड़ें', 'وقت جوڑیں'),
                        ),
                        onPressed: () async {
                          final String? t = await _pickTime(
                            _also.lastOrNull ?? _stops.first.time,
                          );
                          if (t == null ||
                              !mounted ||
                              _also.contains(t) ||
                              t == _stops.first.time)
                            return;
                          setState(() {
                            _also.add(t);
                            _also.sort();
                          });
                        },
                      ),
                  ],
                ),
              ],
              SectionTitle(s.howOften),
              Pick<ScheduleKind>(
                value: _kind,
                options: <ScheduleKind, String>{
                  ScheduleKind.daily: s.dailyRoute,
                  ScheduleKind.once: s.oneTrip,
                },
                onChanged: (ScheduleKind v) => setState(() => _kind = v),
              ),
              const SizedBox(height: 10),
              if (_kind == ScheduleKind.daily)
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (int d = 1; d <= 7; d++)
                      FilterChip(
                        label: Text(s.weekdaysShort[d - 1]),
                        selected: _days.contains(d),
                        onSelected: (bool on) =>
                            setState(() => on ? _days.add(d) : _days.remove(d)),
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
              SectionTitle(
                '${tr('More details', 'और जानकारी', 'اور معلومات')} (${s.optional})',
              ),
              TextFormField(
                controller: _fare,
                decoration: InputDecoration(labelText: s.fare),
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                validator: (String? v) {
                  final String t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  final int? n = int.tryParse(t);
                  return n == null || n > 20000 ? s.errInvalidFare : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _local,
                decoration: InputDecoration(
                  labelText: s.localName,
                  hintText: s.localNameHint,
                ),
                maxLength: 40,
              ),
              TextFormField(
                controller: _operator,
                decoration: InputDecoration(
                  labelText: s.operatorName,
                  hintText: s.operatorHint,
                ),
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
              ),
              TextFormField(
                controller: _notes,
                decoration: InputDecoration(
                  labelText: s.notes,
                  hintText: s.notesHint,
                ),
                textCapitalization: TextCapitalization.sentences,
                maxLength: 200,
                maxLines: 2,
              ),
              Note(
                tr(
                  'Do not write anybody’s name or phone number. Everyone can read this.',
                  'किसी का नाम या फ़ोन नंबर न लिखें। इसे सब पढ़ सकते हैं।',
                  'کسی کا نام یا فون نمبر نہ لکھیں۔ اسے سب پڑھ سکتے ہیں۔',
                ),
                icon: Icons.public,
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('save-route'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Brand.of(context).muted,
                        ),
                      )
                    : Text(s.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
