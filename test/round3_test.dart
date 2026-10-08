import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/logic/activity_summary.dart';
import 'package:gaadi_kab/models/activity.dart';
import 'package:gaadi_kab/services/activity_repository.dart';

PassengerReport _r(String uid, ReportKind k, int stop, String place, int min) =>
    PassengerReport(
      uid: uid,
      date: '2026-09-29',
      kind: k,
      stopIndex: stop,
      place: place,
      at: DateTime(2026, 9, 29, 8, min),
    );

FareReport _f(String uid, int amount, String from, String to) => FareReport(
  uid: uid,
  amount: amount,
  fromIndex: 0,
  toIndex: 1,
  fromPlace: from,
  toPlace: to,
  date: '2026-09-29',
);

void main() {
  group('reports', () {
    test('grouped by kind and stop, newest group first', () {
      final groups = summarizeReports([
        _r('a', ReportKind.waiting, 0, 'Pupri', 5),
        _r('b', ReportKind.waiting, 0, 'Pupri', 10),
        _r('c', ReportKind.came, 0, 'Pupri', 20),
        _r('d', ReportKind.waiting, 1, 'Riga', 1),
      ]);
      expect(groups.length, 3);
      expect(groups.first.kind, ReportKind.came);
      final pupriWaiting = groups.firstWhere(
        (g) => g.kind == ReportKind.waiting && g.place == 'Pupri',
      );
      expect(pupriWaiting.count, 2);
      expect(pupriWaiting.latest, DateTime(2026, 9, 29, 8, 10));
    });

    test('empty', () => expect(summarizeReports([]), isEmpty));

    test('write map and read back', () {
      final r = _r('u1', ReportKind.notCame, 2, 'Riga', 0);
      final m = r.toWriteMap();
      expect(m, {
        'uid': 'u1',
        'date': '2026-09-29',
        'kind': 'notCame',
        'stopIndex': 2,
        'place': 'Riga',
      });
      expect(PassengerReport.fromMap(m)!.kind, ReportKind.notCame);
      expect(PassengerReport.fromMap({'kind': 'nonsense'}), isNull);
    });
  });

  group('joins and gender privacy', () {
    test('gender is NOT written unless the passenger shows it', () {
      const hidden = JoinIntent(
        uid: 'u1',
        date: '2026-09-29',
        people: 3,
        stopIndex: 0,
        place: 'Pupri',
        showGender: false,
        male: 1,
        female: 2,
      );
      final m = hidden.toWriteMap();
      expect(m.containsKey('male'), isFalse);
      expect(m.containsKey('female'), isFalse);
      expect(m['showGender'], isFalse);
    });

    test('gender written when shown', () {
      const shown = JoinIntent(
        uid: 'u2',
        date: '2026-09-29',
        people: 2,
        stopIndex: 1,
        place: 'Riga',
        showGender: true,
        male: 0,
        female: 2,
      );
      expect(shown.toWriteMap()['female'], 2);
      expect(shown.toWriteMap()['male'], 0);
    });

    test('reading ignores gender fields on a hidden entry', () {
      final j = JoinIntent.fromMap({
        'people': 2,
        'showGender': false,
        'male': 2,
        'female': 0,
      })!;
      expect(j.male, isNull);
      expect(j.female, isNull);
    });

    test('summary counts people per stop and only shared gender', () {
      final sum = summarizeJoins([
        const JoinIntent(
          uid: 'a',
          date: 'd',
          people: 3,
          stopIndex: 1,
          place: 'Riga',
          showGender: false,
        ),
        const JoinIntent(
          uid: 'b',
          date: 'd',
          people: 2,
          stopIndex: 0,
          place: 'Pupri',
          showGender: true,
          male: 1,
          female: 1,
        ),
        const JoinIntent(
          uid: 'c',
          date: 'd',
          people: 1,
          stopIndex: 0,
          place: 'Pupri',
          showGender: true,
          male: 0,
          female: 1,
        ),
      ]);
      expect(sum.totalPeople, 6);
      expect(sum.byPlace.keys.toList(), ['Pupri', 'Riga']); // stop order
      expect(sum.byPlace['Pupri'], 3);
      expect(sum.sharedGroups, 2);
      expect(sum.sharedFemale, 2);
      expect(sum.sharedMale, 1);
    });
  });

  group('fares', () {
    test('range and median', () {
      final s = summarizeFares([
        _f('a', 40, 'Pupri', 'Madhubani'),
        _f('b', 30, 'Pupri', 'Madhubani'),
        _f('c', 45, 'Pupri', 'Madhubani'),
        _f('d', 40, 'Pupri', 'Madhubani'),
      ])!;
      expect(s.count, 4);
      expect(s.min, 30);
      expect(s.max, 45);
      expect(s.median, 40);
      expect(summarizeFares([]), isNull);
    });

    test('grouped by stretch, most reported first', () {
      final m = faresByStretch([
        _f('a', 20, 'Riga', 'Madhubani'),
        _f('b', 40, 'Pupri', 'Madhubani'),
        _f('c', 42, 'Pupri', 'Madhubani'),
      ]);
      expect(m.keys.first, 'Pupri → Madhubani');
      expect(m['Riga → Madhubani']!.count, 1);
    });
  });

  test('one entry per person per day: document id', () {
    expect(ActivityRepository.dailyId('uid123', '2026-09-29'), 'uid123_2026-09-29');
  });
}
