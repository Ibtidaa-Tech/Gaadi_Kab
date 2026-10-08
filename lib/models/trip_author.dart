import 'driver_profile.dart';
import 'trip_source.dart';
import 'vehicle_type.dart';

/// Who is saving a trip, and what they know about the vehicle.
///
/// A driver fills this from their profile: name, vehicle number, seats.
/// Somebody adding a route they happen to know fills in far less - and
/// nothing that identifies them, because their name is not published.
class TripAuthor {
  const TripAuthor({
    required this.uid,
    required this.source,
    required this.vehicleType,
    this.name = '',
    this.vehicleLocalName = '',
    this.vehicleNumber = '',
    this.seats = 0,
    this.operatorName = '',
  });

  /// The driver's own posting: verified, and shows their name.
  factory TripAuthor.driver(DriverProfile profile) => TripAuthor(
    uid: profile.uid,
    source: TripSource.driver,
    vehicleType: profile.vehicleType,
    name: profile.name,
    vehicleLocalName: profile.vehicleLocalName,
    vehicleNumber: profile.vehicleNumber,
    seats: profile.seats,
  );

  /// A route somebody knows about. Shown in the app as unverified.
  /// [name] is deliberately left empty: we publish nothing about the adder.
  factory TripAuthor.community({
    required String uid,
    required bool isAdmin,
    required VehicleType vehicleType,
    String vehicleLocalName = '',
    String operatorName = '',
  }) => TripAuthor(
    uid: uid,
    source: isAdmin ? TripSource.admin : TripSource.traveller,
    vehicleType: vehicleType,
    vehicleLocalName: vehicleLocalName,
    operatorName: operatorName,
  );

  final String uid;
  final TripSource source;
  final VehicleType vehicleType;
  final String name;
  final String vehicleLocalName;
  final String vehicleNumber;
  final int seats;
  final String operatorName;

  bool get isDriver => source == TripSource.driver;
}
