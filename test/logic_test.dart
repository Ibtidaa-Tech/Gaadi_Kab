import 'package:flutter_test/flutter_test.dart';
import 'package:gaaditime/engine/sound.dart';
import 'package:gaaditime/kit/update_rule.dart';
import 'package:gaaditime/l10n/strings.dart';
import 'package:gaaditime/logic/clock.dart';
import 'package:gaaditime/logic/place_key.dart';
import 'package:gaaditime/logic/schedule.dart';
import 'package:gaaditime/logic/trust.dart';
import 'package:gaaditime/models/area.dart';
import 'package:gaaditime/models/trip.dart';
import 'package:gaaditime/models/trip_author.dart';
import 'package:gaaditime/models/trip_source.dart';
import 'package:gaaditime/models/vehicle_type.dart';
import 'package:gaaditime/services/trip_repository.dart';
import 'package:gaaditime/state.dart';

final DateTime now = DateTime(2026, 12, 25, 10);
const Area bihar = Area(state: 'Bihar', district: 'Sitamarhi');

Trip trip(
  List<(String, String?)> stops, {
  TimingKind timing = TimingKind.fixed,
  String? from,
  String? to,
  int? every,
  int ok = 0,
  int wrong = 0,
  DateTime? okAt,
  DateTime? changed,
  List<int> days = const <int>[1, 2, 3, 4, 5, 6, 7],
}) => Trip(
  id: '${stops.first.$1}${stops.first.$2}',
  driverId: 'amy',
  driverName: '',
  source: TripSource.traveller,
  vehicleType: VehicleType.erickshaw,
  vehicleLocalName: '',
  vehicleNumber: '',
  seats: 0,
  stops: <Stop>[
    for (final (String p, String? t) in stops)
      Stop(place: p, time: t, area: bihar),
  ],
  scheduleKind: ScheduleKind.daily,
  days: days,
  date: null,
  timing: timing,
  departTime: stops.first.$2,
  windowStart: from,
  windowEnd: to,
  everyMin: every,
  fare: 10,
  notes: '',
  active: true,
  updatedAt: changed ?? now,
  okCount: ok,
  wrongCount: wrong,
  lastOkAt: okAt,
);

void main() {
  setUp(() => appLang.value = AppLang.en);

  group('searching routes people added', () {
    final Trip hindi = trip(<(String, String?)>[
      ('पुपरी', '09:00'),
      ('बाजपट्टी', '09:30'),
      ('सीतामढ़ी', '10:15'),
    ]);

    test('English finds Hindi, in the right direction only', () {
      expect(hindi.serves('Pupri', 'Sitamarhi'), isTrue);
      expect(hindi.serves('Sitamarhi', 'Pupri'), isFalse);
      expect(hindi.indexOfPlace('Bajpatti'), 1);
      expect(
        pairKeysFor(<String>[for (final Stop s in hindi.stops) s.key]),
        contains(bonesPair('Pupri', 'Sitamarhi')),
      );
    });

    test('names that are only close come separately', () {
      final Trip patan = trip(<(String, String?)>[
        ('Patan', '07:00'),
        ('Mehsana', '08:00'),
      ]);
      final ({List<Trip> same, List<Trip> similar}) r =
          TripRepository.splitByName(<Trip>[patan], 'Patna', 'Mehsana');
      expect(r.same, isEmpty);
      expect(r.similar, <Trip>[patan]);
    });

    test('what still comes today is above what has gone', () {
      final Trip gone = trip(<(String, String?)>[
        ('Pupri', '08:00'),
        ('Sitamarhi', '09:00'),
      ]);
      final Trip soon = trip(<(String, String?)>[
        ('Pupri', '11:00'),
        ('Sitamarhi', '12:00'),
      ]);
      final Trip other = trip(
        <(String, String?)>[('Pupri', '10:30'), ('Sitamarhi', '11:30')],
        days: const <int>[1],
      );
      expect(
        TripRepository.rankResults(<Trip>[other, gone, soon], 'Pupri', now),
        <Trip>[soon, gone, other],
      );
    });
  });

  group('next vehicle', () {
    test('every few minutes', () {
      final Trip t = trip(
        <(String, String?)>[('A', null), ('B', null)],
        timing: TimingKind.frequent,
        from: '06:00',
        to: '21:00',
        every: 20,
      );
      expect(t.nextAt(0, 5 * 60), 6 * 60);
      expect(t.nextAt(0, 10 * 60 + 1), 10 * 60 + 20);
      expect(t.nextAt(0, 21 * 60 + 1), isNull);
    });
    test('fixed time', () {
      final Trip t = trip(<(String, String?)>[('A', '09:00'), ('B', '09:40')]);
      expect(t.nextAt(1, 9 * 60 + 30), 9 * 60 + 40);
      expect(t.nextAt(0, 9 * 60 + 30), isNull);
    });
  });

  group('trust', () {
    final List<(String, String?)> s = <(String, String?)>[
      ('A', '09:00'),
      ('B', '10:00'),
    ];
    test('levels', () {
      expect(trustOf(trip(s), now), Trust.fresh);
      expect(trustOf(trip(s, ok: 1, okAt: now), now), Trust.some);
      expect(trustOf(trip(s, ok: 4, wrong: 1, okAt: now), now), Trust.good);
      expect(trustOf(trip(s, ok: 1, wrong: 2, okAt: now), now), Trust.doubtful);
      expect(
        trustOf(
          trip(s, ok: 9, okAt: now.subtract(const Duration(days: 91))),
          now,
        ),
        Trust.old,
      );
    });
    test('no percentage from one or two people', () {
      expect(reliability(trip(s, ok: 2)), isNull);
      expect(reliability(trip(s, ok: 3, wrong: 1)), 75);
    });
    test(
      'points',
      () => expect(pointsFor(routes: 2, confirms: 3, fixes: 1), 31),
    );
  });

  test('a saved route has exactly what the database rules ask for', () {
    final Map<String, dynamic> f =
        TripDraft(
          stops: const <Stop>[
            Stop(place: ' Pupri ', area: bihar),
            Stop(place: 'Sitamarhi', area: bihar),
          ],
          scheduleKind: ScheduleKind.daily,
          days: const <int>[3, 1, 1],
          date: null,
          timing: TimingKind.frequent,
          windowStart: '06:00',
          windowEnd: '21:00',
          everyMin: 10,
          fare: null,
          notes: '',
        ).toFields(
          TripAuthor.community(
            uid: 'amy',
            isAdmin: false,
            vehicleType: VehicleType.tempo,
          ),
        );
    expect(f['days'], <int>[1, 3]);
    expect(f['everyMin'], 10);
    expect(f['timing'], 'frequent');
    expect(f['stopKeys'], <String>[bonesOf('Pupri'), bonesOf('Sitamarhi')]);
    expect(f['districtKeys'], <String>['bihar|sitamarhi']);
    for (final String k in <String>[
      'driverName',
      'vehicleNumber',
      'seats',
      'departTime',
      'date',
      'okCount',
    ]) {
      expect(f.containsKey(k), isFalse, reason: k);
    }
  });

  group('times', () {
    test('12 hours, three languages', () {
      expect(clock(18 * 60 + 5), '6:05 PM');
      expect(clock(24 * 60 + 10), '12:10 AM');
      expect(displayTime(null), '');
      expect(duration(80), '1 h 20 min');
      appLang.value = AppLang.hi;
      expect(duration(80), '1 घंटे 20 मिनट');
      expect(inTime(0), 'अभी');
    });
    test('Urdu keeps the order of a route', () {
      appLang.value = AppLang.ur;
      expect(fromTo('Panvel', 'CSMT'), '\u2068Panvel\u2069 ← \u2068CSMT\u2069');
    });
  });

  group('reminders', () {
    Reminder r(List<int> days, int minute) => Reminder(
      id: 1,
      title: 'x',
      minute: minute,
      before: 10,
      days: days,
      date: DateTime(2026, 12, 25),
    );
    test('once', () {
      expect(
        r(const <int>[], 11 * 60).next(now),
        DateTime(2026, 12, 25, 10, 50),
      );
      expect(r(const <int>[], 10 * 60).next(now), isNull);
    });
    test('every week, even just after midnight', () {
      expect(
        r(const <int>[1], 7 * 60).next(now),
        DateTime(2026, 12, 28, 6, 50),
      );
      expect(r(const <int>[6], 5).next(now), DateTime(2026, 12, 25, 23, 55));
    });
  });

  test('an update can wait seven days, then the app asks for it', () {
    final DateTime start = DateTime(2026, 12, 1);
    final first = updateStep(null, installed: 1, now: start);
    expect(first.step, UpdateStep.remind);
    expect(
      updateStep(
        first.memory,
        installed: 1,
        now: start.add(const Duration(days: 7)),
      ).step,
      UpdateStep.lock,
    );
    expect(
      updateStep(
        first.memory,
        installed: 2,
        now: start.add(const Duration(days: 9)),
      ).step,
      UpdateStep.remind,
    );
  });

  test('phone numbers', () {
    expect(normaliseIndianMobile('+91 98765 43210'), '9876543210');
    expect(normaliseIndianMobile('12345'), isNull);
  });
}
