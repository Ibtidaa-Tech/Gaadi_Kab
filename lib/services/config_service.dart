import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../kit/store.dart';

/// Switches that the admin can change without a new app version:
/// `config/app`. firestore.rules checks them too.
class ConfigService {
  ConfigService._();
  static final ConfigService instance = ConfigService._();

  static const String _key = 'cache.driversOn';

  /// Drivers posting their own vehicles. Off until the licence question for
  /// transport platforms is settled; the app is a timetable until then.
  final ValueNotifier<bool> driversOn = ValueNotifier<bool>(false);

  Future<void> load() async {
    driversOn.value = Store.flag(_key);
    try {
      final DocumentSnapshot<Map<String, dynamic>> d = await FirebaseFirestore
          .instance
          .collection('config')
          .doc('app')
          .get();
      driversOn.value = d.data()?['driversOn'] == true;
      Store.put(_key, driversOn.value);
    } catch (_) {
      // Offline: keep what was last known.
    }
  }

  Future<void> setDrivers(bool on) async {
    await FirebaseFirestore.instance.collection('config').doc('app').set(
      <String, dynamic>{
        'driversOn': on,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
    driversOn.value = on;
    Store.put(_key, on);
  }
}
