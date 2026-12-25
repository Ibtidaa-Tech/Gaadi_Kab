import 'dart:async';

import 'package:flutter/material.dart';

import '../data/timetables.dart';
import '../engine/network.dart';
import '../engine/pack.dart';
import '../engine/sound.dart';
import '../kit/brand.dart';
import '../kit/store.dart';
import '../l10n/strings.dart';
import '../models/place_suggestion.dart';
import '../native.dart';
import '../services/place_repository.dart';
import '../state.dart';
import 'common.dart';

/// Type or say a place in English, Hindi or Urdu. Gives back its name.
class PlaceSearchScreen extends StatefulWidget {
  const PlaceSearchScreen({
    super.key,
    required this.title,
    this.initial = '',
    this.speak = false,
    this.stopsOnly = false,
  });
  final String title, initial;

  /// Starts by listening instead of showing the keyboard.
  final bool speak;

  /// Only stops of the chosen city, for the departure board.
  final bool stopsOnly;

  static Future<String?> open(
    BuildContext context,
    String title, {
    String initial = '',
    bool speak = false,
    bool stopsOnly = false,
  }) => Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => PlaceSearchScreen(
        title: title,
        initial: initial,
        speak: speak,
        stopsOnly: stopsOnly,
      ),
    ),
  );

  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );
  Network? _net;
  List<Spot> _spots = <Spot>[];
  List<PlaceSuggestion> _towns = <PlaceSuggestion>[];

  @override
  void initState() {
    super.initState();
    if (gt.city.isNotEmpty) {
      unawaited(
        Timetables.instance.network(gt.city).then((Network n) {
          if (!mounted) return;
          _net = n;
          _look();
        }, onError: (_) {}),
      );
    }
    if (widget.speak)
      WidgetsBinding.instance.addPostFrameCallback((_) => _listen());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    final String? heard = await Native.listen(widget.title);
    if (!mounted || heard == null || heard.isEmpty) return;
    _c.text = heard;
    _look();
  }

  void _look() {
    final String t = _c.text.trim();
    setState(() => _spots = t.isEmpty ? <Spot>[] : _net?.find(t) ?? <Spot>[]);
    if (widget.stopsOnly) return;
    unawaited(
      PlaceRepository.instance.suggest(t).then((List<PlaceSuggestion> l) {
        if (mounted && _c.text.trim() == t) setState(() => _towns = l);
      }),
    );
  }

  /// The proper name of what was typed, when there is little doubt.
  String? _known(String typed) {
    for (final String n in <String>[
      if (_spots.isNotEmpty) _spots.first.name,
      if (_towns.isNotEmpty) _towns.first.name,
    ]) {
      if (likeness(n, typed) >= .9) return n;
    }
    return null;
  }

  void _done(String name) {
    if (name.trim().isNotEmpty) Navigator.pop(context, name.trim());
  }

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final String typed = _c.text.trim();
    final List<String> before = <String>[];
    for (final Route2 r in <Route2>[...gt.favourites, ...gt.recent]) {
      for (final String n in <String>[r.from, r.to]) {
        if (!before.contains(n) && r.city == gt.city) before.add(n);
      }
    }
    Widget tile(IconData i, String name, String sub, {VoidCallback? onTap}) =>
        ListTile(
          leading: Icon(i),
          title: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: sub.isEmpty
              ? null
              : Text(sub, style: TextStyle(color: b.muted)),
          onTap: onTap ?? () => _done(name),
        );
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: TextField(
                key: const Key('place-text'),
                controller: _c,
                autofocus: !widget.speak,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.words,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: S.of(context).placeHint,
                  suffixIcon: IconButton(
                    tooltip: tr(
                      'Say the place',
                      'जगह का नाम बोलें',
                      'جگہ کا نام بولیں',
                    ),
                    icon: const Icon(Icons.mic_none),
                    onPressed: _listen,
                  ),
                ),
                onChanged: (_) => _look(),
                onSubmitted: (String v) {
                  if (_spots.isNotEmpty && widget.stopsOnly) {
                    _done(_spots.first.name);
                  } else if (!widget.stopsOnly) {
                    _done(_known(v) ?? v);
                  }
                },
              ),
            ),
            Expanded(
              child: ListView(
                children: <Widget>[
                  if (typed.isEmpty)
                    for (final String n in before.take(10))
                      tile(Icons.history, n, ''),
                  for (final Spot s in _spots)
                    ListTile(
                      leading: Icon(
                        kindIcon(
                          s.kinds.contains(Kind.train)
                              ? Kind.train
                              : s.kinds.contains(Kind.metro)
                              ? Kind.metro
                              : Kind.bus,
                        ),
                      ),
                      title: Text(
                        spotName(s),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        <String>[
                          for (final Kind k in Kind.values)
                            if (s.kinds.contains(k)) kindName(k),
                        ].join(' · '),
                        style: TextStyle(color: b.muted),
                      ),
                      onTap: () => _done(s.name),
                    ),
                  if (!widget.stopsOnly) ...<Widget>[
                    for (final PlaceSuggestion p in _towns)
                      tile(
                        p.posted ? Icons.people_outline : Icons.place_outlined,
                        p.name,
                        p.area.label,
                      ),
                    if (typed.isNotEmpty)
                      tile(
                        Icons.arrow_forward,
                        tr(
                          'Use "$typed"',
                          '"$typed" ही लें',
                          '"$typed" ہی لیں',
                        ),
                        '',
                        onTap: () => _done(typed),
                      ),
                  ],
                  if (typed.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Note(
                        tr(
                          'Write in English, हिंदी or اردو. "Pupri" and "पुपरी" find the same place.',
                          'English, हिंदी या اردو में लिखें। "Pupri" और "पुपरी" से एक ही जगह मिलेगी।',
                          'English، हिंदी یا اردو میں لکھیں۔ "Pupri" اور "پوپری" سے ایک ہی جگہ ملے گی۔',
                        ),
                      ),
                    ),
                  if (widget.stopsOnly &&
                      typed.isNotEmpty &&
                      _spots.isEmpty &&
                      _net != null)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Note(
                        tr(
                          'No stop by that name in ${Timetables.instance.city(gt.city)?.en}.',
                          'इस शहर में इस नाम का कोई स्टॉप नहीं है।',
                          'اس شہر میں اس نام کا کوئی اسٹاپ نہیں ہے۔',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: settings.lowData && !widget.stopsOnly
          ? Padding(
              padding: const EdgeInsets.all(10),
              child: Note(
                tr(
                  'Low data is on: names come from this phone only.',
                  'कम डेटा चालू है: नाम सिर्फ़ इस फ़ोन से आ रहे हैं।',
                  'کم ڈیٹا چالو ہے: نام صرف اس فون سے آ رہے ہیں۔',
                ),
              ),
            )
          : null,
    );
  }
}
