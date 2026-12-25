// The timetable engine against the real packs that ship with the app.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaaditime/engine/inflate.dart';
import 'package:gaaditime/engine/network.dart';
import 'package:gaaditime/engine/pack.dart';
import 'package:gaaditime/engine/sound.dart';

Future<Network> load(List<String> ids) async => Network(<Pack>[
  for (final String id in ids)
    Pack.fromJson(
      jsonDecode(
        utf8.decode(
          gunzip(
            (await rootBundle.load('assets/packs/$id.json.gz')).buffer
                .asUint8List(),
          ),
        ),
      ) as Map<String, dynamic>,
    ),
]);

/// A Friday inside every timetable.
final DateTime day = DateTime(2026, 12, 25);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('names', () {
    test('one place in three scripts', () {
      for (final List<String> same in <List<String>>[
        <String>['Pupri', 'पुपरी', 'پوپری'],
        <String>['Sitamarhi', 'सीतामढ़ी', 'سیتامڑھی'],
        <String>['Panvel', 'पनवेल', 'پنویل'],
        <String>['Mumbai', 'मुंबई', 'ممبئی'],
      ]) {
        for (final String a in same) {
          for (final String b in same) {
            expect(bonesOf(a), bonesOf(b), reason: '$a $b');
            expect(similarPlace(a, b), isTrue, reason: '$a $b');
          }
        }
      }
    });

    test('close names are not the same place', () {
      expect(samePlace('Patna', 'Patan'), isFalse);
      expect(samePlace('Pune', 'Panvel'), isFalse);
      expect(similarPlace('Pupri', 'Pupari'), isTrue);
    });

    test('everyday spellings of one name', () {
      expect(samePlace('Sitamadhi', 'Sitamarhi'), isTrue);
      expect(bonesOf('Sitamadhi'), bonesOf('Sitamarhi'));
      expect(bonesOf('Baishali'), bonesOf('Vaishali'));
      expect(samePlace('Kadi', 'Kari'), isFalse);
    });

    test('any text at all is safe', () {
      final Random r = Random(7);
      const String letters =
          'abzy09 -़्ािीुूेैोौंँअआइकखगघचछजटठडढणतथदधनपफबभमयरलवशषसहळابپتٹجچحخدڈرڑزسشصطعغفقکگلمنںوہھءیے।؟😀';
      final List<String> all = letters.split('');
      for (int i = 0; i < 20000; i++) {
        final String a = <String>[
          for (int k = r.nextInt(9); k >= 0; k--) all[r.nextInt(all.length)],
        ].join();
        likeness(a, 'गोरखपुर');
        SoundIndex(a).score(SoundQuery(a));
        SoundQuery(a).near('Gorakhpur', SoundIndex('Gorakhpur'));
      }
      expect(samePlace('Gorakhpur', 'गोरखपुर'), isTrue);
    });

    test('old city names', () {
      expect(soundOf('Bombay'), soundOf('Mumbai'));
      expect(soundOf('CST'), soundOf('CSMT'));
    });
  });

  group('packs', () {
    test('every pack in the list opens, and says where it is from', () async {
      final Map<String, dynamic> m = jsonDecode(
        await rootBundle.loadString('assets/packs/manifest.json'),
      ) as Map<String, dynamic>;
      final List<dynamic> packs = m['packs'] as List<dynamic>;
      expect(packs.length, greaterThanOrEqualTo(25));
      for (final dynamic p in packs) {
        final Network n = await load(<String>[p['id'] as String]);
        expect(
          n.packs.single.stops,
          hasLength(p['stops'] as int),
          reason: '${p['id']}',
        );
        expect(n.packs.single.credit, isNotEmpty);
        expect(n.packs.single.licence, isIn(<String>['ODbL 1.0', 'MIT-0']));
        expect(n.patterns, isNotEmpty);
      }
    });

    test('a damaged file is refused', () {
      expect(
        () => gunzip(Uint8List.fromList(List<int>.filled(40, 7))),
        throwsFormatException,
      );
    });
  });

  group('Mumbai', () {
    late Network n;
    setUpAll(
      () async => n = await load(<String>[
        'mumbai-local',
        'mumbai-metro',
        'mumbai-bus',
      ]),
    );

    test('direct trains from Panvel to CSMT, by the names people use', () {
      final Spot a = n.named('पनवेल')!, b = n.named('CST')!;
      final List<Departure> d = n.direct(a, b, day, 18 * 60);
      expect(d, isNotEmpty);
      expect(d.first.dep, inInclusiveRange(18 * 60, 19 * 60));
      expect(d.first.arr - d.first.dep, inInclusiveRange(70, 95));
      expect(d.any((Departure x) => n.fareOf(x) == 20), isTrue);
      for (int i = 1; i < d.length; i++) {
        expect(d[i].dep, greaterThanOrEqualTo(d[i - 1].dep));
      }
    });

    test('AC locals show no fare, because theirs is higher', () {
      final List<Departure> d = n.direct(
        n.named('Panvel')!,
        n.named('CSMT')!,
        day,
        0,
        limit: 200,
      );
      final Iterable<Departure> ac = d.where(
        (Departure x) => x.pattern.line.title.contains('AC'),
      );
      expect(ac, isNotEmpty);
      expect(ac.every((Departure x) => n.fareOf(x) == null), isTrue);
    });

    test('ways with a change are in order and never go back in time', () {
      final List<Journey> ways = n.plan(
        n.named('Panvel')!,
        n.named('Andheri')!,
        day,
        9 * 60,
      );
      expect(ways.any((Journey j) => j.changes > 0), isTrue);
      for (final Journey j in ways) {
        expect(j.dep, greaterThanOrEqualTo(9 * 60));
        for (int i = 1; i < j.legs.length; i++) {
          expect(j.legs[i].dep, greaterThanOrEqualTo(j.legs[i - 1].arr));
        }
      }
    });

    test('after the last train there is nothing', () {
      expect(
        n.direct(
          n.named('Virar')!,
          n.named('Churchgate')!,
          day,
          23 * 60 + 50,
          until: 1440,
        ),
        isEmpty,
      );
    });

    test('stops near Andheri station', () {
      final List<(Spot, int)> near = n.spotsNear(19.1197, 72.8464);
      expect(near.first.$1.name, contains('Andheri'));
      expect(n.board(near.first.$1, day, 18 * 60), isNotEmpty);
    });
  });

  test('Delhi metro: change at Kashmere Gate, one ticket', () async {
    final Network n = await load(<String>['delhi-metro']);
    final Journey j = n
        .plan(n.named('Rithala')!, n.named('Rajiv Chowk')!, day, 10 * 60)
        .first;
    expect(j.changes, 1);
    expect(j.fare, isNotNull);
    expect(j.minutes, inInclusiveRange(35, 60));
  });
}
