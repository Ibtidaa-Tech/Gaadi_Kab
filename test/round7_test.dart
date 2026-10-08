// Round 7 and 8: the admin area, and a driver claiming an unverified route.
//
// Most of what matters here is server-side and cannot be run without
// Firestore. What CAN be checked here is the part that silently breaks it:
// the strings and field lists in Dart drifting away from firestore.rules.
// Those checks read firestore.rules itself, so a rule edited without the
// Dart, or the other way round, fails here rather than on a phone.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/l10n/strings.dart';
import 'package:gaadi_kab/logic/schedule.dart';
import 'package:gaadi_kab/models/area.dart';
import 'package:gaadi_kab/models/complaint.dart';
import 'package:gaadi_kab/models/driver_profile.dart';
import 'package:gaadi_kab/models/trip.dart';
import 'package:gaadi_kab/models/trip_source.dart';
import 'package:gaadi_kab/models/vehicle_type.dart';
import 'package:gaadi_kab/screens/driver/trip_form_screen.dart';

const S en = S(AppLang.en);
const S hi = S(AppLang.hi);

const _sitamarhi = Area(state: 'Bihar', district: 'Sitamarhi');

const DriverProfile _driver = DriverProfile(
  uid: 'driver-1',
  name: 'Ram Prasad',
  vehicleType: VehicleType.bus,
  vehicleLocalName: 'bus',
  vehicleNumber: 'BR06PA1234',
  seats: 40,
  status: 'active',
  area: _sitamarhi,
);

Trip _trip({
  String id = 'trip-1',
  TripSource source = TripSource.traveller,
  bool active = true,
  String fromPlace = 'Pupri',
  String toPlace = 'Patna',
}) => Trip(
  id: id,
  driverId: 'someone',
  driverName: source == TripSource.driver ? 'Ram Prasad' : '',
  source: source,
  vehicleType: VehicleType.bus,
  vehicleLocalName: 'bus',
  vehicleNumber: '',
  seats: 0,
  stops: [
    Stop(place: fromPlace, time: '07:30', area: _sitamarhi),
    Stop(place: toPlace),
  ],
  scheduleKind: ScheduleKind.daily,
  days: const [1, 2, 3, 4, 5, 6, 7],
  date: null,
  timing: TimingKind.fixed,
  departTime: '07:30',
  windowStart: null,
  windowEnd: null,
  fare: 120,
  notes: 'runs most days',
  active: active,
  updatedAt: null,
  operatorName: 'Sharma Bus Service',
);

/// firestore.rules, read from disk so these tests fail when it drifts.
String rules() => File('firestore.rules').readAsStringSync();

void main() {
  group('the rules and the Dart agree', () {
    test('every complaint reason is in complaintReasons()', () {
      final text = rules();
      final block = RegExp(
        r'function complaintReasons\(\)\s*\{\s*return \[(.*?)\];',
        dotAll: true,
      ).firstMatch(text);
      expect(block, isNotNull, reason: 'complaintReasons() is gone');
      final inRules = RegExp("'([^']+)'")
          .allMatches(block!.group(1)!)
          .map((m) => m.group(1)!)
          .toList();
      expect(
        inRules,
        ComplaintReason.values.map((r) => r.value).toList(),
        reason: 'firestore.rules and ComplaintReason have drifted apart',
      );
    });

    test('both complaint statuses are the ones the rules allow', () {
      expect(ComplaintStatus.all, const ['open', 'done']);
      expect(
        rules(),
        contains("request.resource.data.status in ['open', 'done']"),
      );
    });

    // These four are the whole of the admin's power over other people's
    // data. If a rule here is widened by accident, an admin could rewrite
    // somebody's timings or put their name on a listing.
    test('an admin may change only the fields they should', () {
      final text = rules().replaceAll(RegExp(r'\s+'), ' ');
      for (final fragment in const [
        // hiding or restoring a listing
        "isAdmin() && request.resource.data.diff(resource.data)"
            ".affectedKeys() .hasOnly(['active', 'updatedAt'])",
        // marking a complaint done
        "isAdmin() && request.resource.data.diff(resource.data)"
            ".affectedKeys() .hasOnly(['status'])",
        // blocking or unblocking a driver
        "isAdmin() && request.resource.data.diff(resource.data)"
            ".affectedKeys() .hasOnly(['status', 'updatedAt'])",
      ]) {
        expect(
          text,
          contains(fragment.replaceAll(RegExp(r'\s+'), ' ')),
          reason: 'an admin rule has changed shape: $fragment',
        );
      }
    });

    // The claim rule is the one place a driver can write to a document
    // somebody else owns, so it has to stay tight.
    test('claiming is limited to hiding a route with the same two ends', () {
      final text = rules().replaceAll(RegExp(r'\s+'), ' ');
      for (final fragment in const [
        'function sameEnds(mine, theirs)',
        'function claimedWithOwnTrip(ref)',
        "get(ref).data.driverId == request.auth.uid",
        "get(ref).data.source == 'driver'",
        "resource.data.source != 'driver'",
        'request.resource.data.active == false',
        'request.resource.data.claimedBy == request.auth.uid',
        ".hasOnly(['active', 'claimedBy', 'claimedByTripId', 'updatedAt'])",
      ]) {
        expect(
          text,
          contains(fragment.replaceAll(RegExp(r'\s+'), ' ')),
          reason: 'the claim rule has changed shape: $fragment',
        );
      }
    });

    test('the two claim fields are allowed on a trip', () {
      final text = rules().replaceAll(RegExp(r'\s+'), ' ');
      expect(text, contains("'claimedBy', 'claimedByTripId'"));
      expect(text, contains("isStr(t.claimedBy, 1, 128)"));
      expect(text, contains("isStr(t.claimedByTripId, 1, 40)"));
    });

    test('the admin queue has its composite index', () {
      final indexes = File('firestore.indexes.json').readAsStringSync()
          .replaceAll(RegExp(r'\s+'), ' ');
      expect(indexes, contains('"collectionGroup": "complaints"'));
      expect(
        indexes,
        contains('{ "fieldPath": "status", "order": "ASCENDING" }'),
      );
      expect(
        indexes,
        contains('{ "fieldPath": "at", "order": "DESCENDING" }'),
      );
    });
  });

  group('complaint route label', () {
    Complaint c({String from = 'Pupri', String to = 'Patna'}) => Complaint(
      id: 'u__t',
      uid: 'u',
      tripId: 'trip-9',
      driverId: 'd',
      source: TripSource.traveller,
      reason: ComplaintReason.wrongTiming,
      details: '',
      status: ComplaintStatus.open,
      at: null,
      fromPlace: from,
      toPlace: to,
    );

    test('it reads as the route when both places were copied in', () {
      expect(c().route, 'Pupri → Patna');
    });

    // Complaints filed in round 6 have no places. The admin screen must
    // still show something it can act on rather than an empty line.
    test('it falls back to the trip id when they were not', () {
      expect(c(from: '', to: 'Patna').route, 'trip-9');
      expect(c(from: 'Pupri', to: '').route, 'trip-9');
      expect(c(from: '', to: '').route, 'trip-9');
    });
  });

  group('a report carries the route', () {
    test('the places are copied in from the trip', () {
      final f = ComplaintDraft(
        reason: ComplaintReason.duplicate,
        details: '',
        trip: _trip(),
      ).toFields('rep-1');
      expect(f['fromPlace'], 'Pupri');
      expect(f['toPlace'], 'Patna');
      expect(f['reason'], 'duplicate');
    });

    // The rules cap these at 60 characters, so a long place name must be
    // cut here or the whole report is rejected.
    test('a very long place name is cut to what the rules allow', () {
      final long = 'A' * 200;
      final f = ComplaintDraft(
        reason: ComplaintReason.other,
        details: '',
        trip: _trip(fromPlace: long, toPlace: long),
      ).toFields('rep-1');
      expect((f['fromPlace'] as String).length, 60);
      expect((f['toPlace'] as String).length, 60);
    });
  });

  group('new strings are translated', () {
    test('every admin and claim string differs between the languages', () {
      final pairs = <String, List<String>>{
        'admin': [en.admin, hi.admin],
        'adminQueue': [en.adminQueue, hi.adminQueue],
        'adminNoReports': [en.adminNoReports, hi.adminNoReports],
        'adminNotAllowed': [en.adminNotAllowed, hi.adminNotAllowed],
        'adminHideListing': [en.adminHideListing, hi.adminHideListing],
        'adminShowListing': [en.adminShowListing, hi.adminShowListing],
        'adminDeleteListing': [en.adminDeleteListing, hi.adminDeleteListing],
        'adminBlockDriver': [en.adminBlockDriver, hi.adminBlockDriver],
        'adminUnblockDriver': [en.adminUnblockDriver, hi.adminUnblockDriver],
        'adminMarkDone': [en.adminMarkDone, hi.adminMarkDone],
        'adminDeleteConfirm': [en.adminDeleteConfirm, hi.adminDeleteConfirm],
        'adminBlockConfirm': [en.adminBlockConfirm, hi.adminBlockConfirm],
        'claimRoute': [en.claimRoute, hi.claimRoute],
        'claimRouteExplain': [en.claimRouteExplain, hi.claimRouteExplain],
        'claimRouteTitle': [en.claimRouteTitle, hi.claimRouteTitle],
        'claimDone': [en.claimDone, hi.claimDone],
        'claimOldStays': [en.claimOldStays, hi.claimOldStays],
        'reasonDuplicate': [en.reasonDuplicate, hi.reasonDuplicate],
      };
      pairs.forEach((name, both) {
        expect(both[0].trim(), isNotEmpty, reason: '$name en is empty');
        expect(both[1].trim(), isNotEmpty, reason: '$name hi is empty');
        expect(both[0], isNot(both[1]), reason: '$name is untranslated');
      });
    });

    test('the blocked message counts the listings', () {
      expect(en.adminBlocked(3), contains('3'));
      expect(hi.adminBlocked(3), contains('3'));
    });
  });

  group('the claim form', () {
    setUp(() => appLang.value = AppLang.en);

    Future<void> pumpForm(WidgetTester tester, {Trip? claiming}) async {
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: TripFormScreen(driver: _driver, claiming: claiming),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('claiming fills the form from the route', (tester) async {
      await pumpForm(tester, claiming: _trip());
      expect(find.text(en.claimRouteTitle), findsWidgets);
      // The warning that every field is somebody else's guess.
      expect(find.text(en.claimRouteExplain), findsOneWidget);
      // The route's own values, there to be corrected.
      expect(find.widgetWithText(TextFormField, 'Pupri'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Patna'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '120'), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, 'runs most days'),
        findsOneWidget,
      );
    });

    testWidgets('posting a new trip shows neither', (tester) async {
      await pumpForm(tester);
      expect(find.text(en.claimRouteExplain), findsNothing);
      expect(find.text(en.postTrip), findsOneWidget);
    });

    // A form cannot be an edit and a claim at once: the first updates one
    // document, the second creates one and hides another.
    test('editing and claiming cannot be asked for together', () {
      expect(
        () => TripFormScreen(
          driver: _driver,
          existing: _trip(source: TripSource.driver),
          claiming: _trip(id: 'other'),
        ),
        throwsAssertionError,
      );
    });
  });
}
