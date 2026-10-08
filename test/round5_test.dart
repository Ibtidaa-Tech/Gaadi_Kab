// Round 5: routes added by travellers and by us, shown as unverified.
//
// The point of these tests is the boundary between a driver's own posting and
// a route somebody else added: what gets written, what must NOT get written,
// how it is ordered, and what the screens show.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/l10n/strings.dart';
import 'package:gaadi_kab/logic/schedule.dart';
import 'package:gaadi_kab/models/area.dart';
import 'package:gaadi_kab/models/driver_profile.dart';
import 'package:gaadi_kab/models/live_status.dart';
import 'package:gaadi_kab/models/trip.dart';
import 'package:gaadi_kab/models/trip_author.dart';
import 'package:gaadi_kab/models/trip_source.dart';
import 'package:gaadi_kab/models/vehicle_type.dart';
import 'package:gaadi_kab/screens/traveller/add_route_screen.dart';
import 'package:gaadi_kab/services/legal_service.dart';
import 'package:gaadi_kab/services/trip_repository.dart';
import 'package:gaadi_kab/widgets/trip_card.dart';

/// Labels are read from S, not typed out again, so a reworded string is a
/// failing test rather than a check that quietly passes on nothing.
const S en = S(AppLang.en);

const _patna = Area(state: 'Bihar', district: 'Patna');
const _sitamarhi = Area(state: 'Bihar', district: 'Sitamarhi');

const DriverProfile _driverProfile = DriverProfile(
  uid: 'driver-1',
  name: 'Ram Prasad',
  vehicleType: VehicleType.bus,
  vehicleLocalName: 'bus',
  vehicleNumber: 'BR06PA1234',
  seats: 40,
  status: 'active',
);

TripAuthor _community({String operatorName = ''}) => TripAuthor.community(
  uid: 'trav-9',
  isAdmin: false,
  vehicleType: VehicleType.bus,
  operatorName: operatorName,
);

TripDraft _draft({
  ScheduleKind kind = ScheduleKind.daily,
  TimingKind timing = TimingKind.fixed,
}) => TripDraft(
  stops: [
    Stop(
      place: 'Pupri',
      time: timing == TimingKind.fixed ? '07:30' : null,
      area: _sitamarhi,
    ),
    const Stop(place: 'Patna', area: _patna),
  ],
  scheduleKind: kind,
  days: const [1, 2, 3, 4, 5, 6, 7],
  date: '2026-10-05',
  timing: timing,
  windowStart: timing == TimingKind.whenFull ? '07:00' : null,
  windowEnd: timing == TimingKind.whenFull ? '09:00' : null,
  fare: 120,
  notes: '  heard from the conductor  ',
);

Trip _trip({
  required String id,
  required TripSource source,
  String? departTime = '07:30',
  LiveStatus? live,
  String driverId = 'someone',
}) => Trip(
  id: id,
  driverId: driverId,
  driverName: source == TripSource.driver ? 'Ram Prasad' : '',
  source: source,
  vehicleType: VehicleType.bus,
  vehicleLocalName: 'bus',
  vehicleNumber: source == TripSource.driver ? 'BR06PA1234' : '',
  seats: source == TripSource.driver ? 40 : 0,
  stops: [
    Stop(place: 'Pupri', time: departTime, area: _sitamarhi),
    const Stop(place: 'Patna', area: _patna),
  ],
  scheduleKind: ScheduleKind.daily,
  days: const [1, 2, 3, 4, 5, 6, 7],
  date: null,
  timing: TimingKind.fixed,
  departTime: departTime,
  windowStart: null,
  windowEnd: null,
  fare: 120,
  notes: '',
  active: true,
  updatedAt: null,
  area: _sitamarhi,
  live: live,
);

void main() {
  group('trip source', () {
    test('each name round-trips', () {
      for (final source in TripSource.values) {
        expect(tripSourceFrom(source.name), source);
      }
    });

    // A missing or unknown value must never be read as "the driver posted
    // this". The wrong way round would label a stranger's guess as verified.
    test('missing or unknown counts as a traveller, never as a driver', () {
      expect(tripSourceFrom(null), TripSource.traveller);
      expect(tripSourceFrom(''), TripSource.traveller);
      expect(tripSourceFrom('DRIVER'), TripSource.traveller);
      expect(tripSourceFrom('operator'), TripSource.traveller);
    });

    test('only a driver-posted trip is verified', () {
      expect(_trip(id: 'a', source: TripSource.driver).isVerified, isTrue);
      expect(_trip(id: 'b', source: TripSource.traveller).isVerified, isFalse);
      expect(_trip(id: 'c', source: TripSource.admin).isVerified, isFalse);
    });
  });

  group('trip author', () {
    test("a driver's author carries their profile", () {
      final author = TripAuthor.driver(_driverProfile);
      expect(author.source, TripSource.driver);
      expect(author.uid, 'driver-1');
      expect(author.name, 'Ram Prasad');
      expect(author.vehicleNumber, 'BR06PA1234');
      expect(author.seats, 40);
      expect(author.isDriver, isTrue);
    });

    test('a traveller adding a route publishes no name', () {
      final author = _community(operatorName: 'Sharma Bus Service');
      expect(author.source, TripSource.traveller);
      expect(author.uid, 'trav-9');
      expect(author.name, isEmpty);
      expect(author.vehicleNumber, isEmpty);
      expect(author.seats, 0);
      expect(author.isDriver, isFalse);
      expect(author.operatorName, 'Sharma Bus Service');
    });

    test('an admin adding a route is marked admin, not driver', () {
      final author = TripAuthor.community(
        uid: 'admin-1',
        isAdmin: true,
        vehicleType: VehicleType.bus,
      );
      expect(author.source, TripSource.admin);
      expect(author.name, isEmpty);
    });
  });

  group('what gets written', () {
    test("a driver's trip keeps the driver-only fields", () {
      final f = _draft().toFields(TripAuthor.driver(_driverProfile));
      expect(f['driverName'], 'Ram Prasad');
      expect(f['vehicleNumber'], 'BR06PA1234');
      expect(f['seats'], 40);
      expect(f.containsKey('operatorName'), isFalse);
    });

    // These four keys are what firestore.rules forbids on a community route.
    // If any of them appears here, every save from the add-route screen is
    // rejected by the server.
    test('a community route writes no name, number, seats or live', () {
      final f = _draft().toFields(_community(operatorName: 'Sharma Bus Service'));
      expect(f.containsKey('driverName'), isFalse);
      expect(f.containsKey('vehicleNumber'), isFalse);
      expect(f.containsKey('seats'), isFalse);
      expect(f.containsKey('live'), isFalse);
      expect(f['operatorName'], 'Sharma Bus Service');
    });

    test('an empty operator name is left out rather than stored blank', () {
      expect(_draft().toFields(_community()).containsKey('operatorName'), isFalse);
    });

    test('the route itself is written the same way for both', () {
      final driver = _draft().toFields(TripAuthor.driver(_driverProfile));
      final community = _draft().toFields(_community());
      for (final key in const [
        'stopKeys',
        'pairKeys',
        'state',
        'district',
        'scheduleKind',
        'days',
        'timing',
        'departTime',
        'fare',
        'notes',
        'vehicleType',
      ]) {
        expect(
          community[key],
          driver[key],
          reason: '$key differs between a driver and a community route',
        );
      }
      expect(community['notes'], 'heard from the conductor');
      expect(community['vehicleType'], 'bus');
    });

    // Any key that some drafts write and others do not must be in the list
    // TripRepository.update clears, or an edit would leave the old value
    // behind on a trip that firestore.rules then rejects.
    test('every key that can be absent is one the update path clears', () {
      const cleared = <String>{
        'days',
        'date',
        'departTime',
        'windowStart',
        'windowEnd',
        'driverName',
        'operatorName',
        'vehicleNumber',
        'seats',
      };
      final variants = <Set<String>>[
        for (final kind in ScheduleKind.values)
          for (final timing in TimingKind.values)
            for (final author in [
              TripAuthor.driver(_driverProfile),
              _community(),
              _community(operatorName: 'Sharma Bus Service'),
            ])
              _draft(kind: kind, timing: timing).toFields(author).keys.toSet(),
      ];
      final everywhere = variants.reduce((a, b) => a.intersection(b));
      final anywhere = variants.reduce((a, b) => a.union(b));
      expect(
        anywhere.difference(everywhere),
        cleared,
        reason: 'the optional keys and the cleared list have drifted apart',
      );
    });
  });

  group('search ordering', () {
    final now = DateTime(2026, 9, 30); // a Wednesday

    test("a driver's posting outranks an earlier unverified route", () {
      final ranked = TripRepository.rankResults([
        _trip(id: 'guess', source: TripSource.traveller, departTime: '06:00'),
        _trip(id: 'real', source: TripSource.driver, departTime: '09:00'),
      ], 'pupri', now);
      expect(ranked.map((t) => t.id).toList(), ['real', 'guess']);
    });

    test('two unverified routes stay in time order', () {
      final ranked = TripRepository.rankResults([
        _trip(id: 'later', source: TripSource.traveller, departTime: '09:00'),
        _trip(id: 'earlier', source: TripSource.admin, departTime: '06:00'),
      ], 'pupri', now);
      expect(ranked.map((t) => t.id).toList(), ['earlier', 'later']);
    });

    // Being verified must not lift a cancelled trip above one that is
    // actually running today.
    test('cancelled today sinks below an unverified route', () {
      final ranked = TripRepository.rankResults([
        _trip(
          id: 'cancelled',
          source: TripSource.driver,
          departTime: '06:00',
          live: LiveStatus(date: isoDate(now), state: LiveState.cancelled),
        ),
        _trip(id: 'guess', source: TripSource.traveller, departTime: '09:00'),
      ], 'pupri', now);
      expect(ranked.map((t) => t.id).toList(), ['guess', 'cancelled']);
    });
  });

  group('search ordering keeps a past one-off out', () {
    test('a one-off route added for a date gone by is dropped', () {
      final past = Trip(
        id: 'old',
        driverId: 'trav-9',
        driverName: '',
        source: TripSource.traveller,
        vehicleType: VehicleType.bus,
        vehicleLocalName: '',
        vehicleNumber: '',
        seats: 0,
        stops: const [
          Stop(place: 'Pupri', time: '07:30', area: _sitamarhi),
          Stop(place: 'Patna', area: _patna),
        ],
        scheduleKind: ScheduleKind.once,
        days: const [],
        date: '2026-09-01',
        timing: TimingKind.fixed,
        departTime: '07:30',
        windowStart: null,
        windowEnd: null,
        fare: 120,
        notes: '',
        active: true,
        updatedAt: null,
      );
      final ranked = TripRepository.rankResults([
        past,
        _trip(id: 'live', source: TripSource.traveller),
      ], 'pupri', DateTime(2026, 9, 30));
      expect(ranked.map((t) => t.id).toList(), ['live']);
    });
  });

  group('trip card', () {
    setUp(() => appLang.value = AppLang.en);

    Future<void> pumpCard(WidgetTester tester, Trip trip) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TripCard(trip: trip, fromIndex: 0, onTap: () {})),
        ),
      );
      await tester.pump();
    }

    testWidgets('an unverified route carries the label', (tester) async {
      await pumpCard(tester, _trip(id: 'a', source: TripSource.traveller));
      expect(find.text(en.unverified), findsOneWidget);
    });

    testWidgets('a route we seeded carries it too', (tester) async {
      await pumpCard(tester, _trip(id: 'a', source: TripSource.admin));
      expect(find.text(en.unverified), findsOneWidget);
    });

    testWidgets("a driver's own trip carries no label", (tester) async {
      await pumpCard(tester, _trip(id: 'a', source: TripSource.driver));
      expect(find.text(en.unverified), findsNothing);
    });
  });

  group('add route screen', () {
    setUp(() => appLang.value = AppLang.en);

    // Pre-filled through the constructor on purpose: typing into a place
    // field would ask PlaceRepository for suggestions, and that needs
    // Firestore, which a widget test has no business starting.
    Future<void> pumpForm(
      WidgetTester tester, {
      String from = '',
      String to = '',
    }) async {
      // Tall enough that the whole form is built and nothing has to be
      // scrolled out of sight to reach the Save button.
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: AddRouteScreen(fromPlace: from, toPlace: to)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapSave(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, en.save));
      // Not pumpAndSettle: that would run past the snack bar's own timeout
      // and the message would be gone before we looked for it.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }

    testWidgets('it warns against guessing, and asks for no vehicle number', (
      tester,
    ) async {
      await pumpForm(tester, from: 'Pupri', to: 'Patna');
      expect(find.text(en.addRouteTitle), findsOneWidget);
      expect(find.text(en.addRouteHonesty), findsOneWidget);
      // Those belong to the driver, and this form must not collect them.
      expect(find.text(en.vehicleNumber), findsNothing);
      expect(find.text(en.seatCount), findsNothing);
    });

    testWidgets('an empty form will not save', (tester) async {
      await pumpForm(tester);
      await tapSave(tester);
      expect(find.text(en.fieldRequired), findsNWidgets(2));
    });

    testWidgets('the same place twice will not save', (tester) async {
      await pumpForm(tester, from: 'Pupri', to: 'pupri ');
      await tapSave(tester);
      expect(find.text(en.errSamePlace), findsOneWidget);
    });

    testWidgets('a district is required before saving', (tester) async {
      await pumpForm(tester, from: 'Pupri', to: 'Patna');
      await tapSave(tester);
      // The exact snack bar, not just the two "Choose district" buttons that
      // are on the screen anyway.
      expect(find.text('${en.chooseDistrict}: Pupri'), findsOneWidget);
    });

    testWidgets('a silly fare is refused', (tester) async {
      await pumpForm(tester, from: 'Pupri', to: 'Patna');
      await tester.enterText(
        find.widgetWithText(TextFormField, '${en.fare} (${en.optional})'),
        '99999',
      );
      await tapSave(tester);
      expect(find.text(en.errInvalidFare), findsOneWidget);
    });
  });

  group('the documents cover added routes', () {
    String flatten(String s) =>
        s.replaceAll('**', '').replaceAll(RegExp(r'\s+'), ' ');

    Future<String> load(LegalDoc doc, AppLang lang) async => flatten(
      await rootBundle.loadString(LegalService.instance.assetPath(doc, lang)),
    );

    test('the privacy policy explains a route you add', () async {
      final privacy = await load(LegalDoc.privacy, AppLang.en);
      for (final phrase in const [
        'Routes you add for somebody else',
        'Your name is not published on a route you add',
        'any routes you added for somebody else',
        '"Unverified" label',
      ]) {
        expect(privacy, contains(phrase), reason: 'privacy policy: $phrase');
      }
    });

    test('the terms warn that an added route is nobody\'s promise', () async {
      final terms = await load(LegalDoc.terms, AppLang.en);
      for (final phrase in const [
        'added by other travellers, or by us',
        "they never carry a day's status",
        'add a route that no driver has posted',
        "Do not put a driver's name, a vehicle registration number or a "
            'phone number into a route you add',
      ]) {
        expect(terms, contains(phrase), reason: 'terms: $phrase');
      }
    });

    test('Hindi says it too', () async {
      final privacy = await load(LegalDoc.privacy, AppLang.hi);
      expect(privacy, contains('किसी और के लिए जोड़ा गया रूट'));
      expect(privacy, contains('असत्यापित'));
      final terms = await load(LegalDoc.terms, AppLang.hi);
      expect(terms, contains('असत्यापित'));
      expect(terms, contains('दूसरे यात्रियों ने, या हमने'));
    });
  });
}
