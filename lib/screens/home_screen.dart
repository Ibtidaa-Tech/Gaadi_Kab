import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../logic/place_key.dart';
import '../models/area.dart';
import '../models/trip.dart';
import '../services/settings_service.dart';
import '../services/trip_repository.dart';
import '../ui/errors.dart';
import '../widgets/area_picker.dart';
import '../widgets/language_toggle.dart';
import '../widgets/made_by.dart';
import '../widgets/place_field.dart';
import '../widgets/trip_card.dart';
import 'driver/driver_gate.dart';
import 'legal/account_screen.dart';
import 'traveller/add_route_screen.dart';
import 'trip_detail_screen.dart';

/// Traveller home: search From -> To. No sign-in needed.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();

  bool _loading = false;
  String? _error;
  List<Trip>? _results; // null = no search yet
  String _searchedFromKey = '';

  /// Routes in the chosen district. Read once per session and kept, because
  /// each one is a document read and coming back to this screen is common.
  List<Trip>? _nearby;
  bool _nearbyLoading = false;
  String? _nearbyError;
  Area _nearbyFor = Area.empty;

  @override
  void initState() {
    super.initState();
    homeArea.addListener(_onAreaChanged);
    _loadNearby();
  }

  void _onAreaChanged() {
    if (!mounted) return;
    // A new district means the cached list is about somewhere else.
    setState(() {
      _nearby = null;
      _nearbyError = null;
    });
    _loadNearby();
  }

  /// Reads the district's routes, at most once per district per session.
  Future<void> _loadNearby({bool force = false}) async {
    final area = homeArea.value;
    if (!area.isComplete) return;
    if (!force && _nearby != null && _nearbyFor == area) return;
    if (_nearbyLoading) return;
    setState(() {
      _nearbyLoading = true;
      _nearbyError = null;
    });
    try {
      final trips = await TripRepository.instance.browseDistrict(area);
      if (!mounted) return;
      setState(() {
        _nearby = trips;
        _nearbyFor = area;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _nearbyError = friendlyError(S.of(context), e));
    } finally {
      if (mounted) setState(() => _nearbyLoading = false);
    }
  }

  Future<void> _changeArea() async {
    final picked = await AreaPickerPage.open(context, homeArea.value, '');
    if (picked == null || !picked.isComplete) return;
    // The listener reloads the list.
    await SettingsService.saveHomeArea(picked);
  }

  @override
  void dispose() {
    homeArea.removeListener(_onAreaChanged);
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  bool get _canSearch =>
      placeKey(_fromCtrl.text).isNotEmpty &&
      placeKey(_toCtrl.text).isNotEmpty &&
      placeKey(_fromCtrl.text) != placeKey(_toCtrl.text);

  Future<void> _search() async {
    if (!_canSearch || _loading) return;
    FocusScope.of(context).unfocus();
    final from = _fromCtrl.text;
    final to = _toCtrl.text;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await TripRepository.instance.search(from, to);
      if (!mounted) return;
      setState(() {
        _results = results;
        _searchedFromKey = placeKey(from);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyError(S.of(context), e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Lets the traveller add the route they just failed to find, with what
  /// they typed already filled in. Searches again afterwards so they see it.
  Future<void> _addRoute() async {
    final added = await AddRouteScreen.open(
      context,
      fromPlace: _fromCtrl.text.trim(),
      toPlace: _toCtrl.text.trim(),
    );
    if (added && mounted) await _search();
  }

  void _swap() {
    final a = _fromCtrl.text;
    _fromCtrl.text = _toCtrl.text;
    _toCtrl.text = a;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.appName),
        actions: [
          const LanguageToggle(),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DriverGate()),
            ),
            icon: const Icon(Icons.directions_bus),
            label: Text(s.forDrivers),
          ),
          IconButton(
            tooltip: s.about,
            icon: const Icon(Icons.more_vert),
            onPressed: () => AccountScreen.open(context),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(s.searchIntro),
            const SizedBox(height: 16),
            PlaceField(
              controller: _fromCtrl,
              labelText: s.from,
              hintText: s.placeHint,
              prefixIcon: const Icon(Icons.trip_origin),
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() {}),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: s.swap,
                onPressed: _swap,
                icon: const Icon(Icons.swap_vert),
              ),
            ),
            PlaceField(
              controller: _toCtrl,
              labelText: s.to,
              hintText: s.placeHint,
              prefixIcon: const Icon(Icons.place),
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: _search,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _canSearch && !_loading ? _search : null,
              icon: const Icon(Icons.search),
              label: Text(s.search),
            ),
            const SizedBox(height: 16),
            ..._resultsSection(s),
            // The district's own routes, below the search box: somebody who
            // came to look up one journey should not have to scroll past a
            // list of thirty to reach the search.
            ..._nearbySection(s),
            const MadeBy(padding: EdgeInsets.only(top: 24, bottom: 8)),
          ],
        ),
      ),
    );
  }

  /// "Routes in Sitamarhi, Bihar", or the invitation to choose a district.
  /// Hidden entirely while a search result is on screen — two lists of trips
  /// at once is confusing.
  List<Widget> _nearbySection(S s) {
    if (_results != null && _results!.isNotEmpty) return const [];
    final area = homeArea.value;
    if (!area.isComplete) {
      return [
        const Divider(height: 32),
        Text(s.noAreaYet),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: _changeArea,
            icon: const Icon(Icons.map_outlined),
            label: Text(s.chooseStateDistrict),
          ),
        ),
      ];
    }
    return [
      const Divider(height: 32),
      Row(
        children: [
          Expanded(
            child: Text(
              s.routesIn(area.label),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          TextButton.icon(
            onPressed: _changeArea,
            icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
            label: Text(s.change),
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (_nearbyLoading)
        const Center(child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ))
      else if (_nearbyError != null) ...[
        Text(
          _nearbyError!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        TextButton(
          onPressed: () => _loadNearby(force: true),
          child: Text(s.retry),
        ),
      ] else if ((_nearby ?? const []).isEmpty) ...[
        Text(s.noRoutesInArea),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: _addRoute,
            icon: const Icon(Icons.add_road),
            label: Text(s.addRoute),
          ),
        ),
      ] else ...[
        Text(s.routesInCount(_nearby!.length), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        for (final trip in _nearby!)
          TripCard(
            trip: trip,
            fromIndex: 0,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TripDetailScreen(trip: trip),
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> _resultsSection(S s) {
    if (_loading) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (_error != null) {
      return [
        Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        TextButton(onPressed: _search, child: Text(s.retry)),
      ];
    }
    final results = _results;
    if (results == null) return const [];
    if (results.isEmpty) {
      return [
        Text(s.noResults, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(s.noResultsTip),
        const SizedBox(height: 20),
        Text(s.noResultsAddPrompt),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: _addRoute,
            icon: const Icon(Icons.add_road),
            label: Text(s.addRoute),
          ),
        ),
      ];
    }
    return [
      Text(s.resultsCount(results.length)),
      const SizedBox(height: 8),
      for (final trip in results)
        TripCard(
          trip: trip,
          fromIndex: trip.indexOfKey(_searchedFromKey),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TripDetailScreen(
                trip: trip,
                fromIndex: trip.indexOfKey(_searchedFromKey),
              ),
            ),
          ),
        ),
    ];
  }
}
