// Round 6: reporting a listing from inside the app.
//
// The things worth pinning down here are the ones the server rejects or that
// leak somebody's identity: the stored reason strings, the deterministic
// document id that stops duplicates, the field list, and the fact that a
// report carries nothing about the reporter beyond their account id.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/l10n/strings.dart';
import 'package:gaadi_kab/logic/schedule.dart';
import 'package:gaadi_kab/models/area.dart';
import 'package:gaadi_kab/models/complaint.dart';
import 'package:gaadi_kab/models/trip.dart';
import 'package:gaadi_kab/models/trip_source.dart';
import 'package:gaadi_kab/models/vehicle_type.dart';
import 'package:gaadi_kab/screens/traveller/report_problem_sheet.dart';
import 'package:gaadi_kab/services/legal_service.dart';

const S en = S(AppLang.en);
const S hi = S(AppLang.hi);

const _sitamarhi = Area(state: 'Bihar', district: 'Sitamarhi');

Trip _trip({
  String id = 'trip-1',
  String driverId = 'driver-1',
  TripSource source = TripSource.driver,
}) => Trip(
  id: id,
  driverId: driverId,
  driverName: 'Ram Prasad',
  source: source,
  vehicleType: VehicleType.bus,
  vehicleLocalName: 'bus',
  vehicleNumber: 'BR06PA1234',
  seats: 40,
  stops: const [
    Stop(place: 'Pupri', time: '07:30', area: _sitamarhi),
    Stop(place: 'Patna'),
  ],
  scheduleKind: ScheduleKind.daily,
  days: const [1, 2, 3, 4, 5, 6, 7],
  date: null,
  timing: TimingKind.fixed,
  departTime: '07:30',
  windowStart: null,
  windowEnd: null,
  fare: 120,
  notes: '',
  active: true,
  updatedAt: null,
);

void main() {
  group('complaint reasons', () {
    // These strings are stored in Firestore and listed in complaintReasons()
    // in firestore.rules. Renaming one here without editing the rules makes
    // every report of that kind fail with permission-denied.
    test('the stored values are exactly the ones the rules allow', () {
      expect(ComplaintReason.values.map((r) => r.value).toList(), const [
        'wrongTiming',
        'notRunning',
        'doesNotExist',
        'wrongFare',
        'unsafe',
        'personalInfo',
        // Added in round 8, for a driver's own trip sitting next to the
        // unverified route it replaced.
        'duplicate',
        'spam',
        'other',
      ]);
    });

    test('each value round-trips', () {
      for (final r in ComplaintReason.values) {
        expect(complaintReasonFrom(r.value), r);
      }
    });

    // Unlike a trip's source, there is no safe fallback: turning an
    // unreadable reason into "spam" would invent a complaint nobody made.
    test('an unknown reason is null, not a guess', () {
      expect(complaintReasonFrom(null), isNull);
      expect(complaintReasonFrom(''), isNull);
      expect(complaintReasonFrom('WRONGTIMING'), isNull);
      expect(complaintReasonFrom('harassment'), isNull);
    });

    test('every reason has a label in both languages, and they differ', () {
      for (final r in ComplaintReason.values) {
        expect(r.label(en).trim(), isNotEmpty, reason: '${r.value} en');
        expect(r.label(hi).trim(), isNotEmpty, reason: '${r.value} hi');
        expect(r.label(en), isNot(r.label(hi)), reason: '${r.value} untranslated');
      }
    });

    test('no two reasons share a label', () {
      final labels = ComplaintReason.values.map((r) => r.label(en)).toSet();
      expect(labels.length, ComplaintReason.values.length);
    });
  });

  group('complaint id', () {
    // One document per person per trip is what stops somebody filing the
    // same complaint a hundred times, and it is what firestore.rules checks.
    test('it is uid and trip id, joined the way the rules expect', () {
      expect(
        complaintId(uid: 'abc123', tripId: 'trip-9'),
        'abc123__trip-9',
      );
    });

    test('the same person and trip always gives the same id', () {
      final a = complaintId(uid: 'u1', tripId: 't1');
      final b = complaintId(uid: 'u1', tripId: 't1');
      expect(a, b);
    });

    test('different people, or different trips, give different ids', () {
      final ids = <String>{
        complaintId(uid: 'u1', tripId: 't1'),
        complaintId(uid: 'u2', tripId: 't1'),
        complaintId(uid: 'u1', tripId: 't2'),
      };
      expect(ids.length, 3);
    });
  });

  group('what a report stores', () {
    ComplaintDraft draft({
      ComplaintReason reason = ComplaintReason.wrongTiming,
      String details = '',
      Trip? trip,
    }) => ComplaintDraft(
      reason: reason,
      details: details,
      trip: trip ?? _trip(),
    );

    test('the listing it is about, and who posted it', () {
      final f = draft(details: 'stopped last month').toFields('rep-1');
      expect(f['uid'], 'rep-1');
      expect(f['tripId'], 'trip-1');
      expect(f['driverId'], 'driver-1');
      expect(f['source'], 'driver');
      expect(f['reason'], 'wrongTiming');
      expect(f['details'], 'stopped last month');
    });

    // The whole point of the private complaint: nothing about the person
    // reporting, beyond the account id needed to answer them.
    test('nothing that identifies the reporter beyond their account id', () {
      final f = draft(details: 'x').toFields('rep-1');
      expect(f.keys.toSet(), {
        'uid',
        'tripId',
        'driverId',
        'source',
        'reason',
        'details',
        // Round 7: the route, copied in so the admin queue needs no reads.
        // About the listing, not about the person reporting it.
        'fromPlace',
        'toPlace',
      });
      for (final key in const ['name', 'email', 'photo', 'phone', 'reporterName']) {
        expect(f.containsKey(key), isFalse, reason: 'a report must not carry $key');
      }
    });

    // The rules require a details string of 1-300 characters when the key is
    // present, so an untouched box must leave the key out entirely.
    test('an empty or blank details box is left out, not stored blank', () {
      expect(draft().toFields('rep-1').containsKey('details'), isFalse);
      expect(
        draft(details: '   \n  ').toFields('rep-1').containsKey('details'),
        isFalse,
      );
    });

    test('details are trimmed', () {
      expect(
        draft(details: '  it is wrong  ').toFields('rep-1')['details'],
        'it is wrong',
      );
    });

    test('an unverified route records the source, so an admin sees it', () {
      final f = draft(
        trip: _trip(source: TripSource.traveller),
      ).toFields('rep-1');
      expect(f['source'], 'traveller');
    });

    test('every key written is one the rules allow', () {
      // Mirrors hasOnly(...) in validComplaint(). 'status', 'at' and 'v' are
      // added by ComplaintRepository, not by the draft.
      const allowed = <String>{
        'uid',
        'tripId',
        'driverId',
        'source',
        'reason',
        'details',
        'status',
        'at',
        'v',
        'fromPlace',
        'toPlace',
      };
      for (final reason in ComplaintReason.values) {
        final f = draft(reason: reason, details: 'a note').toFields('rep-1');
        expect(f.keys.toSet().difference(allowed), isEmpty);
      }
    });
  });

  group('the report sheet', () {
    setUp(() => appLang.value = AppLang.en);

    Future<void> pumpSheet(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      // The sheet itself, not ReportProblemSheet.open: open() asks for
      // sign-in first, and signing in needs Firebase.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ReportProblemSheet(trip: _trip())),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tapSend(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, en.reportSend));
      // Not pumpAndSettle: it would run past the snack bar's own timeout.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }

    testWidgets('every reason is offered', (tester) async {
      await pumpSheet(tester);
      for (final reason in ComplaintReason.values) {
        expect(
          find.text(reason.label(en)),
          findsOneWidget,
          reason: '${reason.value} is missing from the sheet',
        );
      }
    });

    testWidgets('it says the report does not reach the driver', (tester) async {
      await pumpSheet(tester);
      expect(find.text(en.reportProblemIntro), findsOneWidget);
      expect(find.text(en.reportPromise), findsOneWidget);
      // Somebody in danger needs the police, not a form.
      expect(find.text(en.reportEmergency), findsOneWidget);
    });

    testWidgets('sending with no reason chosen is refused', (tester) async {
      await pumpSheet(tester);
      await tapSend(tester);
      expect(find.text(en.errNeedReason), findsOneWidget);
    });

    testWidgets('tapping a reason selects it', (tester) async {
      await pumpSheet(tester);
      RadioGroup<ComplaintReason> group() => tester.widget(
        find.byType(RadioGroup<ComplaintReason>),
      );
      expect(group().groupValue, isNull);
      await tester.tap(find.text(en.reasonPersonalInfo));
      await tester.pumpAndSettle();
      expect(group().groupValue, ComplaintReason.personalInfo);
      // And it can be changed.
      await tester.tap(find.text(en.reasonWrongFare));
      await tester.pumpAndSettle();
      expect(group().groupValue, ComplaintReason.wrongFare);
      expect(find.text(en.errNeedReason), findsNothing);
    });

    testWidgets('the details box is optional and capped', (tester) async {
      await pumpSheet(tester);
      final box = find.widgetWithText(
        TextField,
        '${en.reportDetails} (${en.optional})',
      );
      expect(box, findsOneWidget);
      expect(tester.widget<TextField>(box).maxLength, 300);
    });
  });

  group('the documents describe reporting', () {
    String flatten(String s) =>
        s.replaceAll('**', '').replaceAll(RegExp(r'\s+'), ' ');

    Future<String> load(LegalDoc doc, AppLang lang) async => flatten(
      await rootBundle.loadString(LegalService.instance.assetPath(doc, lang)),
    );

    test('the privacy policy says what a report stores and who can read it', () async {
      final privacy = await load(LegalDoc.privacy, AppLang.en);
      for (final phrase in const [
        'Reporting a listing.',
        'A report is private.',
        'never told who reported them',
        "the complaints you filed about other people's listings",
        'open that listing and tap Report a problem',
      ]) {
        expect(privacy, contains(phrase), reason: 'privacy policy: $phrase');
      }
    });

    // The IT Rules 2021 require a grievance route, and Google Play requires
    // an in-app one for an app where users post things. The terms have to
    // point at the button, not only at the email address.
    test('the terms point at the in-app button as well as the email', () async {
      final terms = await load(LegalDoc.terms, AppLang.en);
      for (final phrase in const [
        'tap Report a problem',
        'never shown to the driver or to whoever added the listing',
        'ibtidaatech@gmail.com',
        '24 hours',
        '15 days',
      ]) {
        expect(terms, contains(phrase), reason: 'terms: $phrase');
      }
    });

    test('Hindi says it too', () async {
      final privacy = await load(LegalDoc.privacy, AppLang.hi);
      expect(privacy, contains('किसी लिस्टिंग की शिकायत।'));
      expect(privacy, contains('शिकायत निजी रहती है।'));
      final terms = await load(LegalDoc.terms, AppLang.hi);
      expect(terms, contains('शिकायत करें दबाएँ'));
    });
  });
}
