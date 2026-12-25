import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings.dart';
import '../../logic/schedule.dart';
import '../../models/activity.dart';
import '../../models/trip.dart';
import '../../services/activity_repository.dart';
import '../../ui/errors.dart';

/// Bottom sheets for traveller actions on today's trip (round 3):
/// report, "I'll join", and fare paid. Each saves one document per person
/// (a second save replaces the first).

Future<void> _openSheet(BuildContext context, Widget sheet) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => sheet,
  );
}

Future<void> showReportSheet(
  BuildContext context, {
  required Trip trip,
  required String uid,
  required int defaultStop,
  PassengerReport? existing,
}) => _openSheet(
  context,
  _ReportSheet(
    trip: trip,
    uid: uid,
    defaultStop: defaultStop,
    existing: existing,
  ),
);

Future<void> showJoinSheet(
  BuildContext context, {
  required Trip trip,
  required String uid,
  required int defaultStop,
  JoinIntent? existing,
}) => _openSheet(
  context,
  _JoinSheet(
    trip: trip,
    uid: uid,
    defaultStop: defaultStop,
    existing: existing,
  ),
);

Future<void> showFareSheet(
  BuildContext context, {
  required Trip trip,
  required String uid,
  required int defaultFrom,
  FareReport? existing,
}) => _openSheet(
  context,
  _FareSheet(
    trip: trip,
    uid: uid,
    defaultFrom: defaultFrom,
    existing: existing,
  ),
);

/// Label for a report kind, used on buttons and in "Your report: ...".
String reportKindLabel(S s, ReportKind k) => switch (k) {
  ReportKind.waiting => s.reportWaiting,
  ReportKind.came => s.reportCame,
  ReportKind.notCame => s.reportNotCame,
};

/// Common layout for the three sheets.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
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
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Dropdown of stops [from]..[to] (inclusive), by index.
Widget _stopDropdown({
  required Trip trip,
  required String label,
  required int value,
  required int from,
  required int to,
  required ValueChanged<int> onChanged,
  Key? key,
}) {
  return DropdownButtonFormField<int>(
    key: key,
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (var i = from; i <= to && i < trip.stops.length; i++)
        DropdownMenuItem<int>(value: i, child: Text(trip.stops[i].place)),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

Widget _saveButton(S s, bool saving, VoidCallback onPressed) {
  return FilledButton(
    onPressed: saving ? null : onPressed,
    child: saving
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(s.save),
  );
}

/// Runs a save, shows the right message, closes the sheet on success.
Future<void> _runSave(
  State state,
  void Function(bool) setSaving,
  Future<bool> Function() save,
  String okMessage,
) async {
  final context = state.context;
  final s = S.of(context);
  setSaving(true);
  try {
    final confirmed = await save();
    if (!context.mounted) return;
    showSnack(context, confirmed ? okMessage : s.savedOffline);
    Navigator.of(context).pop();
  } catch (e) {
    if (!context.mounted) return;
    showSnack(context, friendlyError(s, e));
  } finally {
    if (context.mounted) setSaving(false);
  }
}

// ---------------------------------------------------------------- report

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.trip,
    required this.uid,
    required this.defaultStop,
    this.existing,
  });

  final Trip trip;
  final String uid;
  final int defaultStop;
  final PassengerReport? existing;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  late ReportKind _kind = widget.existing?.kind ?? ReportKind.waiting;
  // Clamped: the trip may have fewer stops now than when this was saved.
  late int _stop = (widget.existing?.stopIndex ?? widget.defaultStop).clamp(
    0,
    widget.trip.stops.length - 1,
  );
  bool _saving = false;

  void _setSaving(bool v) => setState(() => _saving = v);

  Future<void> _save() {
    final s = S.of(context);
    final r = PassengerReport(
      uid: widget.uid,
      date: isoDate(DateTime.now()),
      kind: _kind,
      stopIndex: _stop,
      place: widget.trip.stops[_stop].place,
    );
    return _runSave(
      this,
      _setSaving,
      () => ActivityRepository.instance.setReport(widget.trip.id, r),
      s.reportSaved,
    );
  }

  Future<void> _remove() {
    final s = S.of(context);
    final e = widget.existing!;
    return _runSave(
      this,
      _setSaving,
      () => ActivityRepository.instance.deleteReport(
        widget.trip.id,
        e.uid,
        e.date,
      ),
      s.removed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final last = widget.trip.stops.length - 1;
    return _SheetFrame(
      title: s.reportTitle,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in ReportKind.values)
              ChoiceChip(
                label: Text(reportKindLabel(s, k)),
                selected: _kind == k,
                onSelected: (_) => setState(() => _kind = k),
              ),
          ],
        ),
        const SizedBox(height: 16),
        _stopDropdown(
          trip: widget.trip,
          label: s.whereAreYou,
          value: _stop,
          from: 0,
          to: last,
          onChanged: (v) => setState(() => _stop = v),
        ),
        const SizedBox(height: 16),
        _saveButton(s, _saving, _save),
        if (widget.existing != null)
          TextButton(
            onPressed: _saving ? null : _remove,
            child: Text(s.removeMyReport),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- join

class _Counter extends StatelessWidget {
  const _Counter({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          onPressed: value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

class _JoinSheet extends StatefulWidget {
  const _JoinSheet({
    required this.trip,
    required this.uid,
    required this.defaultStop,
    this.existing,
  });

  final Trip trip;
  final String uid;
  final int defaultStop;
  final JoinIntent? existing;

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  static const int maxPeople = 10; // must match firestore.rules

  late int _people = (widget.existing?.people ?? 1).clamp(1, maxPeople);
  // Boarding can't be at the last stop. Clamped in case the trip changed.
  late int _stop = (widget.existing?.stopIndex ?? widget.defaultStop).clamp(
    0,
    widget.trip.stops.length - 2,
  );
  // Off by default: nothing about gender is saved unless the passenger
  // turns this on.
  late bool _showGender = widget.existing?.showGender ?? false;
  late int _male = widget.existing?.male ?? 0;
  late int _female = widget.existing?.female ?? 0;
  bool _saving = false;

  void _setSaving(bool v) => setState(() => _saving = v);

  Future<void> _save() async {
    final s = S.of(context);
    if (_showGender && _male + _female != _people) {
      showSnack(context, s.errGenderSum(_people));
      return;
    }
    final j = JoinIntent(
      uid: widget.uid,
      date: isoDate(DateTime.now()),
      people: _people,
      stopIndex: _stop,
      place: widget.trip.stops[_stop].place,
      showGender: _showGender,
      male: _showGender ? _male : null,
      female: _showGender ? _female : null,
    );
    await _runSave(
      this,
      _setSaving,
      () => ActivityRepository.instance.setJoin(widget.trip.id, j),
      s.joinSaved,
    );
  }

  Future<void> _cancel() {
    final s = S.of(context);
    final e = widget.existing!;
    return _runSave(
      this,
      _setSaving,
      () =>
          ActivityRepository.instance.deleteJoin(widget.trip.id, e.uid, e.date),
      s.removed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final boardLast = widget.trip.stops.length - 2; // can't board at the end
    return _SheetFrame(
      title: s.joinTitle,
      children: [
        _Counter(
          label: s.howManyPeople,
          value: _people,
          min: 1,
          max: maxPeople,
          onChanged: (v) => setState(() => _people = v),
        ),
        const SizedBox(height: 8),
        _stopDropdown(
          trip: widget.trip,
          label: s.boardAt,
          value: _stop,
          from: 0,
          to: boardLast,
          onChanged: (v) => setState(() => _stop = v),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _showGender,
          onChanged: (v) => setState(() => _showGender = v),
          title: Text(s.showGenderToDriver),
          subtitle: Text(s.showGenderHelp),
        ),
        if (_showGender) ...[
          _Counter(
            label: s.women,
            value: _female,
            min: 0,
            max: maxPeople,
            onChanged: (v) => setState(() => _female = v),
          ),
          _Counter(
            label: s.men,
            value: _male,
            min: 0,
            max: maxPeople,
            onChanged: (v) => setState(() => _male = v),
          ),
        ],
        const SizedBox(height: 16),
        _saveButton(s, _saving, _save),
        if (widget.existing != null)
          TextButton(
            onPressed: _saving ? null : _cancel,
            child: Text(s.cancelJoin),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- fare

class _FareSheet extends StatefulWidget {
  const _FareSheet({
    required this.trip,
    required this.uid,
    required this.defaultFrom,
    this.existing,
  });

  final Trip trip;
  final String uid;
  final int defaultFrom;
  final FareReport? existing;

  @override
  State<_FareSheet> createState() => _FareSheetState();
}

class _FareSheetState extends State<_FareSheet> {
  final _formKey = GlobalKey<FormState>();
  late int _from;
  late int _to;
  late final TextEditingController _amount;
  bool _saving = false;

  int get _last => widget.trip.stops.length - 1;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _from = (e?.fromIndex ?? widget.defaultFrom).clamp(0, _last - 1);
    _to = (e?.toIndex ?? _last).clamp(_from + 1, _last);
    _amount = TextEditingController(text: e == null ? '' : '${e.amount}');
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _setSaving(bool v) => setState(() => _saving = v);

  Future<void> _save() async {
    final s = S.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final f = FareReport(
      uid: widget.uid,
      amount: int.parse(_amount.text.trim()),
      fromIndex: _from,
      toIndex: _to,
      fromPlace: widget.trip.stops[_from].place,
      toPlace: widget.trip.stops[_to].place,
      date: isoDate(DateTime.now()),
    );
    await _runSave(
      this,
      _setSaving,
      () => ActivityRepository.instance.setFare(widget.trip.id, f),
      s.fareSaved,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Form(
      key: _formKey,
      child: _SheetFrame(
        title: s.reportFare,
        children: [
          _stopDropdown(
            trip: widget.trip,
            label: s.from,
            value: _from,
            from: 0,
            to: _last - 1,
            onChanged: (v) => setState(() {
              _from = v;
              if (_to <= _from) _to = _from + 1;
            }),
          ),
          const SizedBox(height: 12),
          _stopDropdown(
            // New key when "From" changes, so the list of later stops resets.
            key: ValueKey<String>('fare-to-$_from'),
            trip: widget.trip,
            label: s.to,
            value: _to,
            from: _from + 1,
            to: _last,
            onChanged: (v) => setState(() => _to = v),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _amount,
            decoration: InputDecoration(
              labelText: s.amountPaid,
              prefixText: '₹ ',
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              return (n == null || n < 1 || n > 20000)
                  ? s.errInvalidFare
                  : null;
            },
          ),
          const SizedBox(height: 16),
          _saveButton(s, _saving, _save),
        ],
      ),
    );
  }
}
