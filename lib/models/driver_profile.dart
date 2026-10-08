import 'package:cloud_firestore/cloud_firestore.dart';

import 'area.dart';
import 'vehicle_type.dart';

/// Public driver profile: `drivers/{uid}`.
/// The mobile number is NOT here; it lives in `drivers/{uid}/private/contact`,
/// readable only by the driver and admins.
class DriverProfile {
  const DriverProfile({
    required this.uid,
    required this.name,
    required this.vehicleType,
    required this.vehicleLocalName,
    required this.vehicleNumber,
    required this.seats,
    required this.status,
    this.area = Area.empty,
  });

  final String uid;
  final String name;
  final VehicleType vehicleType;
  final String vehicleLocalName;
  final String vehicleNumber;
  final int seats;

  /// 'active' or 'blocked'. Only an admin can change it (see firestore.rules).
  final String status;

  /// Home state and district (asked from round 2; empty on older profiles).
  final Area area;

  bool get isActive => status == 'active';

  factory DriverProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return DriverProfile(
      uid: doc.id,
      name: (d['name'] as String?) ?? '',
      vehicleType: VehicleType.fromValue(d['vehicleType'] as String?),
      vehicleLocalName: (d['vehicleLocalName'] as String?) ?? '',
      vehicleNumber: (d['vehicleNumber'] as String?) ?? '',
      seats: (d['seats'] as num?)?.toInt() ?? 0,
      status: (d['status'] as String?) ?? 'active',
      area: Area(
        state: (d['state'] as String?) ?? '',
        district: (d['district'] as String?) ?? '',
      ),
    );
  }

  /// Fields the driver may set. Status, timestamps and schema version are
  /// added by DriverRepository.
  Map<String, dynamic> editableFields() => <String, dynamic>{
    'name': name,
    'vehicleType': vehicleType.value,
    'vehicleLocalName': vehicleLocalName,
    'vehicleNumber': vehicleNumber,
    'seats': seats,
    'permitConfirmed': true,
    'state': area.state.trim(),
    'district': area.district.trim(),
  };
}
