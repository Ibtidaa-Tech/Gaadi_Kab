// Round 9: browsing a district, passenger/driver mode, and the credit line.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/l10n/strings.dart';
import 'package:gaadi_kab/logic/place_key.dart';
import 'package:gaadi_kab/logic/schedule.dart';
import 'package:gaadi_kab/models/area.dart';
import 'package:gaadi_kab/models/driver_profile.dart';
import 'package:gaadi_kab/models/trip.dart';
import 'package:gaadi_kab/models/trip_author.dart';
import 'package:gaadi_kab/models/vehicle_type.dart';
import 'package:gaadi_kab/screens/home_screen.dart';
import 'package:gaadi_kab/screens/traveller/choose_area_screen.dart';
import 'package:gaadi_kab/services/settings_service.dart';
import 'package:gaadi_kab/widgets/made_by.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const S en = S(AppLang.en);
const S hi = S(AppLang.hi);

const _sitamarhi = Area(state: 'Bihar', district: 'Sitamarhi');
const _patna = Area(state: 'Bihar', district: 'Patna');

const DriverProfile _driverProfile = DriverProfile(
  uid: 'driver-1',
  name: 'Ram Prasad',
  vehicleType: VehicleType.bus,
  vehicleLocalName: 'bus',
  vehicleNumber: 'BR06PA1234',
  seats: 40,
  status: 'active',
);

TripDraft _draft(List<Stop> stops) => TripDraft(
  stops: stops,
  scheduleKind: ScheduleKind.daily,
  days: const [1, 2, 3, 4, 5, 6, 7],
  date: null,
  timing: TimingKind.fixed,
  windowStart: null,
  windowEnd: null,
  fare: 120,
  notes: '',
);

List<String> _districtKeysOf(List<Stop> stops) =>
    (_draft(stops).toFields(TripAuthor.driver(_driverProfile))['districtKeys']
            as List)
        .cast<String>();

void main() {
  group('district keys', () {
    test('state and district become one normalised key', () {
      expect(districtKey('Bihar', 'Sitamarhi'), 'bihar|sitamarhi');
      expect(districtKey(' BIHAR ', 'Sita-marhi'), 'bihar|sitamarhi');
      expect(districtKey('Uttar Pradesh', 'Gorakhpur'), 'uttarpradesh|gorakhpur');
    });

    // The browse query matches on this key, so a half-filled area must make
    // no key at all rather than one that something could match by accident.
    test('a missing half makes no key', () {
      expect(districtKey('', 'Sitamarhi'), '');
      expect(districtKey('Bihar', ''), '');
      expect(districtKey('', ''), '');
      expect(districtKey('  ', ' '), '');
    });

    test('Devanagari survives, as it does for place keys', () {
      expect(districtKey('बिहार', 'सीतामढ़ी'), 'बिहार|सीतामढ़ी');
    });

    test('the two scripts are different keys, as with place names', () {
      expect(
        districtKey('Bihar', 'Sitamarhi'),
        isNot(districtKey('बिहार', 'सीतामढ़ी')),
      );
    });

    test('repeats collapse and order is kept', () {
      expect(
        districtKeysFor(['a|b', 'c|d', 'a|b', '', 'e|f']),
        ['a|b', 'c|d', 'e|f'],
      );
    });

    test('nothing but empties gives an empty list', () {
      expect(districtKeysFor(['', '', '']), isEmpty);
    });
  });

  group('what a trip stores for browsing', () {
    // The whole point of the field: a route from the next district that
    // passes through yours has to appear when you browse yours.
    test('every district on the route is stored, not only the first', () {
      final keys = _districtKeysOf(const [
        Stop(place: 'Pupri', time: '07:30', area: _sitamarhi),
        Stop(place: 'Patna', area: _patna),
      ]);
      expect(keys, ['bihar|sitamarhi', 'bihar|patna']);
    });

    test('a route inside one district stores it once', () {
      final keys = _districtKeysOf(const [
        Stop(place: 'Pupri', time: '07:30', area: _sitamarhi),
        Stop(place: 'Sursand', area: _sitamarhi),
        Stop(place: 'Sitamarhi', area: _sitamarhi),
      ]);
      expect(keys, ['bihar|sitamarhi']);
    });

    // Trips from round 1 have stops with no district at all.
    test('a stop with no district contributes nothing', () {
      final keys = _districtKeysOf(const [
        Stop(place: 'Pupri', time: '07:30', area: _sitamarhi),
        Stop(place: 'Somewhere'),
      ]);
      expect(keys, ['bihar|sitamarhi']);
    });

    test('no districts at all leaves an empty list, not a missing field', () {
      final fields = _draft(const [
        Stop(place: 'A', time: '07:30'),
        Stop(place: 'B'),
      ]).toFields(TripAuthor.driver(_driverProfile));
      expect(fields.containsKey('districtKeys'), isTrue);
      expect(fields['districtKeys'], isEmpty);
    });

    // The rules cap the array at 12, one per stop.
    test('the array never exceeds one key per stop', () {
      final stops = [
        for (var i = 0; i < 12; i++)
          Stop(
            place: 'Stop$i',
            time: i == 0 ? '07:30' : null,
            area: Area(state: 'Bihar', district: 'D$i'),
          ),
      ];
      expect(_districtKeysOf(stops).length, 12);
    });
  });

  group('the rules and the index know about districtKeys', () {
    test('the field is allowed and capped', () {
      final text = File('firestore.rules').readAsStringSync()
          .replaceAll(RegExp(r'\s+'), ' ');
      expect(text, contains("'districtKeys'"));
      expect(text, contains('t.districtKeys is list'));
      expect(text, contains('t.districtKeys.size() <= 12'));
    });

    test('the browse query has its composite index', () {
      final indexes = File('firestore.indexes.json').readAsStringSync()
          .replaceAll(RegExp(r'\s+'), ' ');
      expect(
        indexes,
        contains('{ "fieldPath": "districtKeys", "arrayConfig": "CONTAINS" }'),
      );
    });
  });

  group('the credit line', () {
    setUp(() => appLang.value = AppLang.en);

    testWidgets('it says Ibtidaa Tech, spelled as two words', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: MadeBy())),
      );
      await tester.pump();
      expect(
        find.text('Designed and developed by Ibtidaa Tech'),
        findsOneWidget,
      );
    });

    // "Ibtidaa Tech" is the registered name, so it is what the Terms, the
    // Privacy Policy and the Play listing must say. Two spellings of the
    // company in one app is a weakness in a dispute, not a style choice.
    test('the English and Hindi lines use the registered spelling', () {
      expect(en.designedBy, contains('Ibtidaa Tech'));
      expect(hi.designedBy, contains('Ibtidaa Tech'));
    });

    // The one-word form is checked for everywhere, because a half-done
    // rename is worse than either spelling on its own.
    test('nothing anywhere still uses the one-word form', () {
      for (final path in const [
        'assets/legal/privacy-v1-en.md',
        'assets/legal/terms-v1-en.md',
        'assets/legal/privacy-v1-hi.md',
        'assets/legal/terms-v1-hi.md',
        'lib/l10n/strings.dart',
        'README.md',
      ]) {
        final text = File(path).readAsStringSync();
        // The email address and the domain are lower case and stay as they
        // are; only the display name changed.
        expect(
          text.contains('IbtidaaTech'),
          isFalse,
          reason: '$path still spells the company as one word',
        );
      }
    });

    test('the legal documents name the company', () {
      for (final name in const [
        'privacy-v1-en.md',
        'terms-v1-en.md',
        'privacy-v1-hi.md',
        'terms-v1-hi.md',
      ]) {
        final text = File('assets/legal/$name').readAsStringSync();
        expect(
          text,
          contains('Ibtidaa Tech'),
          reason: '$name does not name the company',
        );
        // The grievance address must survive the rename untouched.
        expect(text, contains('ibtidaatech@gmail.com'));
      }
    });
  });

  group('choosing a district', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      appLang.value = AppLang.en;
      appMode.value = AppMode.passenger;
      homeArea.value = Area.empty;
    });

    testWidgets('it explains why, and promises not to ask for a location', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: ChooseAreaScreen(onDone: () {})),
      );
      await tester.pumpAndSettle();
      expect(find.text(en.chooseAreaTitle), findsOneWidget);
      expect(find.text(en.chooseAreaWhy), findsOneWidget);
      expect(find.text(en.chooseAreaPrivate), findsOneWidget);
    });

    testWidgets('it cannot be saved until a district is chosen', (
      tester,
    ) async {
      var done = false;
      await tester.pumpWidget(
        MaterialApp(home: ChooseAreaScreen(onDone: () => done = true)),
      );
      await tester.pumpAndSettle();
      final save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, en.chooseAreaSave),
      );
      expect(save.onPressed, isNull);
      expect(done, isFalse);
    });

    // Search never needed an account or a location. A second compulsory wall
    // after the consent screen would undo that, so skipping must work.
    testWidgets('skipping finishes and is remembered', (tester) async {
      var done = false;
      await tester.pumpWidget(
        MaterialApp(home: ChooseAreaScreen(onDone: () => done = true)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, en.chooseAreaSkip));
      await tester.pumpAndSettle();
      expect(done, isTrue);
      expect(await SettingsService.homeAreaAsked(), isTrue);
      // Skipping chooses nothing.
      expect(homeArea.value.isComplete, isFalse);
    });

    testWidgets('somebody who has answered is not asked again', (tester) async {
      await SettingsService.skipHomeArea();
      await tester.pumpWidget(
        const MaterialApp(home: AreaGate(child: Text('THE APP'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('THE APP'), findsOneWidget);
      expect(find.text(en.chooseAreaTitle), findsNothing);
    });

    testWidgets('somebody who has not is asked before the app', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: AreaGate(child: Text('THE APP'))),
      );
      await tester.pumpAndSettle();
      expect(find.text(en.chooseAreaTitle), findsOneWidget);
      expect(find.text('THE APP'), findsNothing);
    });

    // This is the shape of the bug that stopped the consent screen working
    // in 0.4.1: setState given a callback that returns a Future.
    testWidgets('answering opens the app without a restart', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: AreaGate(child: Text('THE APP'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, en.chooseAreaSkip));
      await tester.pumpAndSettle();
      expect(find.text('THE APP'), findsOneWidget);
    });

    test('a saved district comes back, a half-filled one does not', () async {
      await SettingsService.saveHomeArea(_sitamarhi);
      homeArea.value = Area.empty;
      await SettingsService.loadHomeSettings();
      expect(homeArea.value, _sitamarhi);

      await SettingsService.saveHomeArea(const Area(state: 'Bihar'));
      homeArea.value = Area.empty;
      await SettingsService.loadHomeSettings();
      expect(homeArea.value.isComplete, isFalse);
    });
  });

  group('passenger and driver mode', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      appMode.value = AppMode.passenger;
      homeArea.value = Area.empty;
    });

    test('passenger is the default', () async {
      await SettingsService.loadHomeSettings();
      expect(appMode.value, AppMode.passenger);
    });

    test('the chosen mode is remembered', () async {
      await SettingsService.saveMode(AppMode.driver);
      expect(appMode.value, AppMode.driver);
      appMode.value = AppMode.passenger;
      await SettingsService.loadHomeSettings();
      expect(appMode.value, AppMode.driver);
    });

    test('both modes have a translated label', () {
      expect(en.modePassenger, isNot(hi.modePassenger));
      expect(en.modeDriver, isNot(hi.modeDriver));
      expect(en.modeWhy, isNot(hi.modeWhy));
    });
  });

  group('the home screen without a district', () {
    setUp(() {
      appLang.value = AppLang.en;
      homeArea.value = Area.empty;
    });

    // With no district chosen nothing is read, so this screen can be pumped
    // without Firestore — which is also what makes the first open free.
    testWidgets('it invites you to choose one, and credits Ibtidaa Tech', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();
      expect(find.text(en.noAreaYet), findsOneWidget);
      expect(find.widgetWithText(FilledButton, en.chooseStateDistrict),
          findsOneWidget);
      expect(find.byType(MadeBy), findsOneWidget);
      // Search is still the main thing on the screen.
      expect(find.widgetWithText(FilledButton, en.search), findsOneWidget);
    });
  });

  group('new strings are translated', () {
    test('every round 9 string differs between the languages', () {
      final pairs = <String, List<String>>{
        'chooseAreaTitle': [en.chooseAreaTitle, hi.chooseAreaTitle],
        'chooseAreaWhy': [en.chooseAreaWhy, hi.chooseAreaWhy],
        'chooseStateDistrict': [en.chooseStateDistrict, hi.chooseStateDistrict],
        'chooseAreaSave': [en.chooseAreaSave, hi.chooseAreaSave],
        'chooseAreaSkip': [en.chooseAreaSkip, hi.chooseAreaSkip],
        'chooseAreaPrivate': [en.chooseAreaPrivate, hi.chooseAreaPrivate],
        'change': [en.change, hi.change],
        'noAreaYet': [en.noAreaYet, hi.noAreaYet],
        'noRoutesInArea': [en.noRoutesInArea, hi.noRoutesInArea],
        'mode': [en.mode, hi.mode],
        'searchRoutes': [en.searchRoutes, hi.searchRoutes],
      };
      pairs.forEach((name, both) {
        expect(both[0].trim(), isNotEmpty, reason: '$name en is empty');
        expect(both[1].trim(), isNotEmpty, reason: '$name hi is empty');
        expect(both[0], isNot(both[1]), reason: '$name is untranslated');
      });
    });

    test('the two counted strings carry their numbers', () {
      expect(en.routesInCount(4), contains('4'));
      expect(hi.routesInCount(4), contains('4'));
      expect(en.routesIn('Sitamarhi, Bihar'), contains('Sitamarhi'));
      expect(hi.routesIn('सीतामढ़ी'), contains('सीतामढ़ी'));
    });
  });
}
