import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/data/india_places.dart';
import 'package:gaadi_kab/logic/schedule.dart';
import 'package:gaadi_kab/models/area.dart';
import 'package:gaadi_kab/models/driver_profile.dart';
import 'package:gaadi_kab/models/live_status.dart';
import 'package:gaadi_kab/models/place_suggestion.dart';
import 'package:gaadi_kab/models/trip.dart';
import 'package:gaadi_kab/models/trip_author.dart';
import 'package:gaadi_kab/models/vehicle_type.dart';

const _tinyJson = '''
{"source":"test","asOf":"2026-09-23",
 "states":["Bihar","Uttar Pradesh"],
 "districts":[["Madhubani",0],["Sitamarhi",0],["Mau",1]],
 "places":[["Madhuban",2],["Madhubani",0],["Pupri",1],["Riga",1],["Sitamarhi",1]]}
''';

void main() {
  group('IndiaPlaces (small sample)', () {
    final p = IndiaPlaces.fromJson(_tinyJson);

    test('states and districts', () {
      expect(p.states, ['Bihar', 'Uttar Pradesh']);
      expect(p.indexOfState('bihar'), 0);
      expect(p.indexOfState('Nowhere'), -1);
      expect(p.districtsOf(0), ['Madhubani', 'Sitamarhi']);
      expect(p.districtsOf(1), ['Mau']);
    });

    test('prefix match with district labels', () {
      final m = p.match('madhu');
      expect(m.map((s) => s.name).toList(), ['Madhuban', 'Madhubani']);
      expect(m.first.area.label, 'Mau, Uttar Pradesh');
      expect(m.last.area.label, 'Madhubani, Bihar');
      expect(p.match('pupri').single.area.label, 'Sitamarhi, Bihar');
      expect(p.match('zzz'), isEmpty);
      expect(p.match('m', limit: 1).length, 1);
    });
  });

  group('IndiaPlaces (real asset)', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('loads the bundled list', () async {
      await IndiaPlaces.load();
      final p = IndiaPlaces.instance;
      expect(p.states.length, 36);
      final bihar = p.indexOfState('Bihar');
      expect(bihar, greaterThanOrEqualTo(0));
      expect(p.districtsOf(bihar).length, 38);
      expect(p.districtsOf(bihar), contains('Sitamarhi'));
      final pupri = p.match('pupri');
      expect(
        pupri.any((s) => s.area.label == 'Sitamarhi, Bihar'),
        isTrue,
      );
    });
  });

  group('mergeSuggestions', () {
    const bihar = Area(state: 'Bihar', district: 'Sitamarhi');
    const other = Area(state: 'Bihar', district: 'Madhubani');

    test('posted first, no duplicates, limit', () {
      final posted = [
        const PlaceSuggestion(name: 'Pupri', area: bihar, posted: true),
      ];
      final builtIn = [
        const PlaceSuggestion(name: 'pupri', area: bihar, posted: false),
        const PlaceSuggestion(name: 'Pupri', area: other, posted: false),
      ];
      final m = mergeSuggestions(posted, builtIn);
      expect(m.length, 2);
      expect(m.first.posted, isTrue);
      expect(m.last.area, other);
      expect(mergeSuggestions(posted, builtIn, limit: 1).length, 1);
    });
  });

  group('Area', () {
    test('label and completeness', () {
      expect(const Area(state: 'Bihar', district: 'Sitamarhi').label,
          'Sitamarhi, Bihar');
      expect(const Area(state: 'Bihar').label, 'Bihar');
      expect(const Area(state: 'Bihar').isComplete, isFalse);
      expect(Area.empty.isComplete, isFalse);
    });
  });

  group('LiveStatus', () {
    test('only counts for its own day', () {
      final today = DateTime(2026, 9, 28);
      final l = LiveStatus.fromMap({
        'date': isoDate(today),
        'state': 'delayed',
        'delayMin': 30,
      })!;
      expect(l.state, LiveState.delayed);
      expect(l.isFor(today), isTrue);
      expect(l.isFor(today.add(const Duration(days: 1))), isFalse);
    });

    test('bad data is ignored', () {
      expect(LiveStatus.fromMap(null), isNull);
      expect(LiveStatus.fromMap({'date': '2026-09-28', 'state': 'late'}), isNull);
    });

    test('write map keeps only fields for the chosen state', () {
      const l = LiveStatus(
        date: '2026-09-28',
        state: LiveState.cancelled,
        delayMin: 30,
        newTime: '09:00',
        note: '  rain  ',
      );
      expect(l.toWriteMap(), {
        'date': '2026-09-28',
        'state': 'cancelled',
        'note': 'rain',
      });
    });
  });

  group('TripDraft.toFields', () {
    test('stores each stop district and the trip start district', () {
      const driver = DriverProfile(
        uid: 'u1',
        name: 'Khurram',
        vehicleType: VehicleType.auto,
        vehicleLocalName: 'tempo',
        vehicleNumber: 'BR06PA1234',
        seats: 6,
        status: 'active',
        area: Area(state: 'Bihar', district: 'Sitamarhi'),
      );
      const draft = TripDraft(
        stops: [
          Stop(
            place: ' Pupri ',
            time: '08:00',
            area: Area(state: 'Bihar', district: 'Sitamarhi'),
          ),
          Stop(
            place: 'Madhubani',
            area: Area(state: 'Bihar', district: 'Madhubani'),
          ),
        ],
        scheduleKind: ScheduleKind.daily,
        days: [1, 2, 3, 4, 5, 6, 7],
        date: null,
        timing: TimingKind.fixed,
        windowStart: null,
        windowEnd: null,
        fare: 40,
        notes: '',
      );
      // Round 5: toFields takes a TripAuthor, so the same code serves a
      // driver and somebody adding a route they know.
      final f = draft.toFields(TripAuthor.driver(driver));
      expect(f['state'], 'Bihar');
      expect(f['district'], 'Sitamarhi');
      expect(f['pairKeys'], ['pupri>madhubani']);
      final stops = f['stops'] as List;
      expect((stops[1] as Map)['district'], 'Madhubani');
      expect((stops[0] as Map)['place'], 'Pupri');
    });
  });
}
