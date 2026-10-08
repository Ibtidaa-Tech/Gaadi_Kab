import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/logic/place_key.dart';
import 'package:gaadi_kab/logic/schedule.dart';

void main() {
  group('placeKey', () {
    test('ignores case, spaces and punctuation', () {
      expect(placeKey('Pupri'), 'pupri');
      expect(placeKey('  PU-PRI  '), 'pupri');
      expect(placeKey('India Gate'), placeKey('indiagate'));
    });

    test('keeps Devanagari', () {
      expect(placeKey(' पुपरी '), 'पुपरी');
    });

    test('different scripts do not match (known limit)', () {
      expect(placeKey('Pupri') == placeKey('पुपरी'), isFalse);
    });
  });

  group('pairKeysFor', () {
    test('every earlier -> later stop, in order', () {
      expect(
        pairKeysFor(['a', 'b', 'c']).toSet(),
        {'a>b', 'a>c', 'b>c'},
      );
    });

    test('no reverse pairs, no self pairs, no duplicates', () {
      final pairs = pairKeysFor(['a', 'b', 'a']);
      expect(pairs.toSet(), {'a>b', 'b>a'});
      expect(pairs.length, 2);
    });

    test('12 stops give at most 66 pairs (firestore.rules limit)', () {
      final keys = [for (var i = 0; i < 12; i++) 's$i'];
      expect(pairKeysFor(keys).length, 66);
    });

    test('search key matches a stored pair', () {
      final stored = pairKeysFor([placeKey('Pupri'), placeKey('Sitamarhi')]);
      expect(stored.contains(searchPairKey(' pupri', 'SITAMARHI ')), isTrue);
      expect(stored.contains(searchPairKey('Sitamarhi', 'Pupri')), isFalse);
    });
  });

  group('vehicle number and mobile', () {
    test('vehicle number normalised', () {
      expect(normaliseVehicleNumber('br 06 pa-1234'), 'BR06PA1234');
      expect(vehicleNumberPattern.hasMatch('BR06PA1234'), isTrue);
      expect(vehicleNumberPattern.hasMatch('BR06'), isFalse);
    });

    test('mobile accepts common formats', () {
      expect(normaliseIndianMobile('9876543210'), '9876543210');
      expect(normaliseIndianMobile('+91 98765 43210'), '9876543210');
      expect(normaliseIndianMobile('09876543210'), '9876543210');
      expect(normaliseIndianMobile('1234567890'), isNull);
      expect(normaliseIndianMobile('98765'), isNull);
    });
  });

  group('schedule', () {
    final saturday = DateTime(2026, 9, 26); // weekday 6
    final monday = DateTime(2026, 9, 28); // weekday 1

    test('daily route runs on chosen weekdays only', () {
      expect(
        runsOnDay(kind: ScheduleKind.daily, days: [6, 7], date: null, day: saturday),
        isTrue,
      );
      expect(
        runsOnDay(kind: ScheduleKind.daily, days: [6, 7], date: null, day: monday),
        isFalse,
      );
    });

    test('one-off trip runs on its date only', () {
      expect(
        runsOnDay(kind: ScheduleKind.once, days: [], date: '2026-09-26', day: saturday),
        isTrue,
      );
      expect(
        runsOnDay(kind: ScheduleKind.once, days: [], date: '2026-09-26', day: monday),
        isFalse,
      );
    });

    test('past one-off trips are hidden', () {
      expect(
        isPastOneOff(kind: ScheduleKind.once, date: '2026-09-25', today: saturday),
        isTrue,
      );
      expect(
        isPastOneOff(kind: ScheduleKind.once, date: '2026-09-26', today: saturday),
        isFalse,
      );
      expect(
        isPastOneOff(kind: ScheduleKind.daily, date: null, today: saturday),
        isFalse,
      );
    });

    test('isoDate pads', () {
      expect(isoDate(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('time', () {
    test('minutesOf', () {
      expect(minutesOf('07:30'), 450);
      expect(minutesOf('24:00'), isNull);
      expect(minutesOf(null), isNull);
    });

    test('displayTime', () {
      expect(displayTime('00:05'), '12:05 AM');
      expect(displayTime('07:30'), '7:30 AM');
      expect(displayTime('12:00'), '12:00 PM');
      expect(displayTime('19:45'), '7:45 PM');
    });

    test('displayDate', () {
      expect(displayDate('2026-09-26'), '26/09/2026');
    });
  });
}
