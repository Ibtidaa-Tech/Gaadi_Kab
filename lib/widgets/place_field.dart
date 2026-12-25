import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/place_suggestion.dart';
import '../services/place_repository.dart';

/// A place text field that shows suggestions as the person types:
/// places drivers have used (marked with a bus icon) and towns/districts
/// from the built-in list. Picking one fills the field and calls
/// [onSelected] with its district.
class PlaceField extends StatefulWidget {
  const PlaceField({
    super.key,
    required this.controller,
    required this.labelText,
    this.hintText,
    this.prefixIcon,
    this.validator,
    this.onSelected,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.maxLength,
  });

  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final Widget? prefixIcon;
  final FormFieldValidator<String>? validator;
  final ValueChanged<PlaceSuggestion>? onSelected;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputAction? textInputAction;
  final int? maxLength;

  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return RawAutocomplete<PlaceSuggestion>(
          textEditingController: widget.controller,
          focusNode: _focusNode,
          displayStringForOption: (o) => o.name,
          optionsBuilder: (value) =>
              PlaceRepository.instance.suggest(value.text),
          onSelected: (o) {
            widget.onSelected?.call(o);
            widget.onChanged?.call(o.name);
          },
          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              textCapitalization: TextCapitalization.words,
              textInputAction: widget.textInputAction,
              maxLength: widget.maxLength,
              decoration: InputDecoration(
                labelText: widget.labelText,
                hintText: widget.hintText,
                prefixIcon: widget.prefixIcon,
              ),
              validator: widget.validator,
              onChanged: widget.onChanged,
              onFieldSubmitted: (_) {
                onFieldSubmitted();
                widget.onSubmitted?.call();
              },
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            final list = options.toList();
            return Align(
              alignment: AlignmentDirectional.topStart,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: 280, maxWidth: width),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final o = list[i];
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          o.posted
                              ? Icons.directions_bus
                              : Icons.place_outlined,
                          size: 20,
                        ),
                        title: Text(o.name),
                        subtitle: Text(
                          o.posted
                              ? '${o.area.label} · ${s.hasVehicles}'
                              : o.area.label,
                        ),
                        onTap: () => onSelected(o),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
