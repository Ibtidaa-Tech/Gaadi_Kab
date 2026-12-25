// The words stored in the database have to be the ones firestore.rules allows.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gaaditime/logic/schedule.dart';
import 'package:gaaditime/models/complaint.dart';
import 'package:gaaditime/models/fix.dart';
import 'package:gaaditime/models/vehicle_type.dart';

void main() {
  final String rules = File('firestore.rules').readAsStringSync();
  void allowed(Iterable<String> words) {
    for (final String w in words) {
      expect(rules, contains("'$w'"), reason: w);
    }
  }

  test(
    'vehicle kinds',
    () => allowed(VehicleType.values.map((VehicleType v) => v.value)),
  );
  test(
    'timing kinds',
    () => allowed(TimingKind.values.map((TimingKind v) => v.name)),
  );
  test('corrections', () => allowed(FixKind.values.map((FixKind v) => v.name)));
  test(
    'complaints',
    () => allowed(ComplaintReason.values.map((ComplaintReason v) => v.name)),
  );
  test('drivers stay off unless the switch says so', () {
    expect(rules, contains('driversOn == true'));
  });
}
