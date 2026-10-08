import 'package:flutter/material.dart';

import '../data/india_places.dart';
import '../l10n/strings.dart';
import '../logic/place_key.dart';
import '../models/area.dart';

/// State + district dropdowns, each with an "Other" option that opens a text
/// field. Must sit inside a [Form] (it uses form validators).
class AreaPicker extends StatefulWidget {
  const AreaPicker({super.key, required this.initial, required this.onChanged});

  final Area initial;
  final ValueChanged<Area> onChanged;

  @override
  State<AreaPicker> createState() => _AreaPickerState();
}

class _AreaPickerState extends State<AreaPicker> {
  static const int _other = -1;

  int? _stateIdx; // null = not chosen, _other = typed
  int? _districtIdx; // index into districtsOf(_stateIdx), or _other
  final TextEditingController _stateText = TextEditingController();
  final TextEditingController _districtText = TextEditingController();

  IndiaPlaces get _places => IndiaPlaces.instance;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    if (_places.states.isEmpty) {
      // Built-in list unavailable: plain text entry.
      _stateIdx = _other;
      _districtIdx = _other;
      _stateText.text = init.state;
      _districtText.text = init.district;
      return;
    }
    if (init.state.trim().isNotEmpty) {
      final si = _places.indexOfState(init.state);
      if (si >= 0) {
        _stateIdx = si;
      } else {
        _stateIdx = _other;
        _stateText.text = init.state;
      }
    }
    if (init.district.trim().isNotEmpty && _stateIdx != null) {
      final si = _stateIdx!;
      final di = si >= 0
          ? _places
                .districtsOf(si)
                .indexWhere((d) => placeKey(d) == placeKey(init.district))
          : -1;
      if (di >= 0) {
        _districtIdx = di;
      } else {
        _districtIdx = _other;
        _districtText.text = init.district;
      }
    }
  }

  @override
  void dispose() {
    _stateText.dispose();
    _districtText.dispose();
    super.dispose();
  }

  Area _current() {
    final si = _stateIdx;
    final di = _districtIdx;
    String state = '';
    String district = '';
    if (si != null) {
      state = si == _other ? _stateText.text.trim() : _places.states[si];
    }
    if (di != null) {
      if (di == _other) {
        district = _districtText.text.trim();
      } else if (si != null && si >= 0) {
        final list = _places.districtsOf(si);
        if (di < list.length) district = list[di];
      }
    }
    return Area(state: state, district: district);
  }

  void _emit() => widget.onChanged(_current());

  String? _textValidator(S s, String? v) =>
      (v == null || v.trim().length < 2) ? s.fieldRequired : null;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final si = _stateIdx;
    final showStateDropdown = _places.states.isNotEmpty;
    final districts = (si != null && si >= 0)
        ? _places.districtsOf(si)
        : const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showStateDropdown)
          DropdownButtonFormField<int>(
            initialValue: _stateIdx,
            isExpanded: true,
            menuMaxHeight: 420,
            decoration: InputDecoration(labelText: s.stateLabel),
            items: [
              for (var i = 0; i < _places.states.length; i++)
                DropdownMenuItem<int>(value: i, child: Text(_places.states[i])),
              DropdownMenuItem<int>(value: _other, child: Text(s.otherOption)),
            ],
            validator: (v) => v == null ? s.fieldRequired : null,
            onChanged: (v) {
              setState(() {
                _stateIdx = v;
                _districtIdx = v == _other ? _other : null;
                _districtText.clear();
              });
              _emit();
            },
          ),
        if (si == _other) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _stateText,
            decoration: InputDecoration(labelText: s.stateNameLabel),
            textCapitalization: TextCapitalization.words,
            maxLength: 60,
            validator: (v) => _textValidator(s, v),
            onChanged: (_) => _emit(),
          ),
        ],
        if (si != null && si >= 0) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            // New key per state so the district choice resets.
            key: ValueKey<String>('district-$si'),
            initialValue: _districtIdx,
            isExpanded: true,
            menuMaxHeight: 420,
            decoration: InputDecoration(labelText: s.districtLabel),
            items: [
              for (var i = 0; i < districts.length; i++)
                DropdownMenuItem<int>(value: i, child: Text(districts[i])),
              DropdownMenuItem<int>(value: _other, child: Text(s.otherOption)),
            ],
            validator: (v) => v == null ? s.fieldRequired : null,
            onChanged: (v) {
              setState(() {
                _districtIdx = v;
                if (v != _other) _districtText.clear();
              });
              _emit();
            },
          ),
        ],
        if (_districtIdx == _other) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _districtText,
            decoration: InputDecoration(labelText: s.districtNameLabel),
            textCapitalization: TextCapitalization.words,
            maxLength: 60,
            validator: (v) => _textValidator(s, v),
            onChanged: (_) => _emit(),
          ),
        ],
      ],
    );
  }
}

/// Full page to choose the district of one stop. Returns the chosen [Area],
/// or null if the person goes back.
class AreaPickerPage extends StatefulWidget {
  const AreaPickerPage({super.key, required this.initial, required this.place});

  final Area initial;
  final String place;

  static Future<Area?> open(BuildContext context, Area initial, String place) {
    return Navigator.of(context).push<Area>(
      MaterialPageRoute<Area>(
        builder: (_) => AreaPickerPage(initial: initial, place: place),
      ),
    );
  }

  @override
  State<AreaPickerPage> createState() => _AreaPickerPageState();
}

class _AreaPickerPageState extends State<AreaPickerPage> {
  final _formKey = GlobalKey<FormState>();
  late Area _area = widget.initial;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.chooseDistrict)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.place.trim().isNotEmpty) ...[
                Text(
                  s.districtOfPlace(widget.place.trim()),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
              ],
              AreaPicker(
                initial: widget.initial,
                onChanged: (a) => _area = a,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  if (_formKey.currentState?.validate() ?? false) {
                    Navigator.of(context).pop(_area);
                  }
                },
                child: Text(s.save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
