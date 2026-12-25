// Small building blocks that give every screen the same look.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import 'brand.dart';
import 'store.dart';

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Row(
      children: <Widget>[
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    return Material(
      color: b.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: b.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class KeyValue extends StatelessWidget {
  final String k, v;
  final bool strong;
  const KeyValue(this.k, this.v, {super.key, this.strong = false});
  @override
  Widget build(BuildContext context) {
    final Widget value = SelectableText(
      v,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontSize: strong ? 24 : 17,
        height: 1.2,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w700,
        fontFeatures: kTabular,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Flexible(
            flex: 2,
            child: Text(
              k,
              style: TextStyle(fontSize: 15.5, color: Brand.of(context).muted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            flex: 3,
            // A headline number shrinks to fit; it never splits across lines.
            child: strong
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: value,
                  )
                : value,
          ),
        ],
      ),
    );
  }
}

/// A row of choices; the chosen one is filled.
class Pick<T> extends StatelessWidget {
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  const Pick({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    final Brand b = Brand.of(context);
    return Container(
      decoration: BoxDecoration(
        color: b.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: b.line, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: <Widget>[
          for (final MapEntry<T, String> o in options.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: o.key == value,
                child: InkWell(
                  onTap: () {
                    tick();
                    onChanged(o.key);
                  },
                  child: Container(
                    color: o.key == value ? cs.primary : null,
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      o.value,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: o.key == value ? cs.onPrimary : cs.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class NumField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? suffix, prefix;
  final ValueChanged<String>? onChanged;
  final bool signed;
  const NumField(
    this.controller,
    this.label, {
    super.key,
    this.suffix,
    this.prefix,
    this.onChanged,
    this.signed = false,
  });
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    keyboardType: TextInputType.numberWithOptions(
      decimal: true,
      signed: signed,
    ),
    inputFormatters: <TextInputFormatter>[
      FilteringTextInputFormatter.allow(
        RegExp(signed ? r'[0-9.,\-]' : '[0-9.,]'),
      ),
    ],
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      fontFeatures: kTabular,
    ),
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      prefixText: prefix,
    ),
  );
}

/// Number typed by a person: allows 1,20,000 style commas.
double? parseNum(String s) => double.tryParse(s.replaceAll(',', '').trim());

/// The open ring from the Ibtidaa Tech logo, with a node at its tip.
/// With [value] set it becomes a progress ring.
class OpenRing extends CustomPainter {
  final double value, width;
  final Color track, color, node;
  const OpenRing({
    required this.value,
    required this.width,
    required this.track,
    required this.color,
    required this.node,
  });
  static const double start = math.pi * -.16; // just past the logo's gap
  static const double sweep = math.pi * 1.72;

  @override
  void paint(Canvas canvas, Size s) {
    final double r = s.shortestSide / 2 - width * 1.4;
    final Offset c = s.center(Offset.zero);
    final Rect rect = Rect.fromCircle(center: c, radius: r);
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = track;
    canvas.drawArc(rect, start, sweep, false, p);
    final double v = value.clamp(0, 1);
    if (v > 0) {
      canvas.drawArc(rect, start, sweep * v, false, p..color = color);
    }
    final double a = start + sweep * v;
    canvas.drawCircle(
      c + Offset(math.cos(a), math.sin(a)) * r,
      width * 1.15,
      Paint()..color = node,
    );
  }

  @override
  bool shouldRepaint(OpenRing o) =>
      o.value != value ||
      o.color != color ||
      o.track != track ||
      o.node != node;
}

class RingIcon extends StatelessWidget {
  final IconData icon;
  const RingIcon(this.icon, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 168,
    height: 168,
    child: CustomPaint(
      painter: OpenRing(
        value: 1,
        width: 11,
        track: Colors.white,
        color: Colors.white,
        node: appInfo.accent,
      ),
      child: Icon(icon, size: 62, color: Colors.white),
    ),
  );
}

/// A page opened from the menu or the tool list.
class ToolPage extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback? onShare;
  final List<Widget> actions;
  final bool scroll;
  const ToolPage({
    super.key,
    required this.title,
    required this.child,
    this.onShare,
    this.actions = const <Widget>[],
    this.scroll = true,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: <Widget>[
        ...actions,
        if (onShare != null)
          IconButton(
            key: const Key('tool-share'),
            tooltip: tr('Share', 'शेयर करें', 'شیئر کریں'),
            icon: const Icon(Icons.share_outlined),
            onPressed: onShare,
          ),
      ],
    ),
    body: SafeArea(
      child: scroll
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: child,
            )
          : child,
    ),
  );
}

class Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const Empty(this.icon, this.text, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 44, color: Brand.of(context).muted),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Brand.of(context).muted),
          ),
          if (action != null) ...<Widget>[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

Future<String?> askText(
  BuildContext context,
  String title, {
  String initial = '',
  String hint = '',
  String? ok,
}) {
  final TextEditingController c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (BuildContext d) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (String v) => Navigator.pop(d, v.trim()),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: Text(tr('Cancel', 'रद्द करें', 'منسوخ کریں')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, c.text.trim()),
          child: Text(ok ?? tr('Save', 'सेव करें', 'محفوظ کریں')),
        ),
      ],
    ),
  );
}

void push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));
