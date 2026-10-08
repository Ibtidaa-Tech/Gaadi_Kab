import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/strings.dart';
import '../../logic/place_key.dart';
import '../../models/area.dart';
import '../../models/driver_profile.dart';
import '../../models/vehicle_type.dart';
import '../../services/driver_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/area_picker.dart';

/// Driver registration and profile editing.
/// Only vehicles with a passenger permit (yellow plate) can be listed.
class DriverProfileForm extends StatefulWidget {
  const DriverProfileForm({
    super.key,
    required this.uid,
    required this.suggestedName,
    required this.existing,
    required this.onSaved,
  });

  final String uid;
  final String suggestedName;

  /// null = new registration.
  final DriverProfile? existing;
  final VoidCallback onSaved;

  @override
  State<DriverProfileForm> createState() => _DriverProfileFormState();
}

class _DriverProfileFormState extends State<DriverProfileForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final TextEditingController _phone = TextEditingController();
  late final TextEditingController _localName;
  late final TextEditingController _vehicleNumber;
  late final TextEditingController _seats;
  late VehicleType _type;
  late bool _permit;
  late Area _area;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? widget.suggestedName);
    _localName = TextEditingController(text: e?.vehicleLocalName ?? '');
    _vehicleNumber = TextEditingController(text: e?.vehicleNumber ?? '');
    _type = e?.vehicleType ?? VehicleType.auto;
    _seats = TextEditingController(
      text: '${e?.seats ?? _type.defaultSeats}',
    );
    _permit = e != null; // existing drivers already confirmed
    _area = e?.area ?? Area.empty;
    if (e != null) _loadPhone();
  }

  Future<void> _loadPhone() async {
    try {
      final phone = await DriverRepository.instance.getPhone(widget.uid);
      if (!mounted || phone == null) return;
      _phone.text = phone;
    } catch (_) {
      // Not fatal: the driver can type it again.
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _localName.dispose();
    _vehicleNumber.dispose();
    _seats.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_permit) {
      showSnack(context, s.permitRequired);
      return;
    }
    final profile = DriverProfile(
      uid: widget.uid,
      name: _name.text.trim(),
      vehicleType: _type,
      vehicleLocalName: _localName.text.trim(),
      vehicleNumber: normaliseVehicleNumber(_vehicleNumber.text),
      seats: int.parse(_seats.text.trim()),
      status: widget.existing?.status ?? 'active',
      area: _area,
    );
    setState(() => _saving = true);
    try {
      final confirmed = await DriverRepository.instance.save(
        profile: profile,
        phone: normaliseIndianMobile(_phone.text)!,
        isNew: widget.existing == null,
      );
      if (!mounted) return;
      showSnack(context, confirmed ? s.profileSaved : s.savedOffline);
      widget.onSaved();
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
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _name,
            decoration: InputDecoration(labelText: s.yourName),
            textCapitalization: TextCapitalization.words,
            maxLength: 60,
            validator: (v) =>
                (v == null || v.trim().length < 2) ? s.fieldRequired : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _phone,
            decoration: InputDecoration(
              labelText: s.mobileNumber,
              helperText: s.mobileHelp,
              prefixText: '+91 ',
            ),
            keyboardType: TextInputType.phone,
            validator: (v) =>
                normaliseIndianMobile(v ?? '') == null ? s.invalidMobile : null,
          ),
          const SizedBox(height: 16),
          Text(s.homeArea, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          AreaPicker(initial: _area, onChanged: (a) => _area = a),
          const SizedBox(height: 16),
          InputDecorator(
            decoration: InputDecoration(labelText: s.vehicleType),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<VehicleType>(
                value: _type,
                isExpanded: true,
                isDense: true,
                items: [
                  for (final t in VehicleType.values)
                    DropdownMenuItem<VehicleType>(
                      value: t,
                      child: Text(t.label(s), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (t) {
                  if (t == null) return;
                  setState(() {
                    // Update the seat suggestion only if the driver hasn't
                    // changed it from the previous type's default.
                    if (_seats.text.trim() == '${_type.defaultSeats}') {
                      _seats.text = '${t.defaultSeats}';
                    }
                    _type = t;
                  });
                },
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _localName,
            decoration: InputDecoration(
              labelText: '${s.localName} (${s.optional})',
              hintText: s.localNameHint,
            ),
            maxLength: 40,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _vehicleNumber,
            decoration: InputDecoration(
              labelText: s.vehicleNumber,
              hintText: s.vehicleNumberHint,
            ),
            textCapitalization: TextCapitalization.characters,
            validator: (v) => vehicleNumberPattern.hasMatch(
                  normaliseVehicleNumber(v ?? ''),
                )
                ? null
                : s.invalidVehicleNumber,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _seats,
            decoration: InputDecoration(labelText: s.seatCount),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              return (n == null || n < 1 || n > 80) ? s.invalidSeats : null;
            },
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: _permit,
            onChanged: (v) => setState(() => _permit = v ?? false),
            title: Text(s.permitConfirm),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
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
        ],
      ),
    );
  }
}
