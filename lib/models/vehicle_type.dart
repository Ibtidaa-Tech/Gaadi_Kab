import '../l10n/strings.dart';

/// Vehicle categories. The `value` strings are stored in Firestore and
/// checked by firestore.rules (function vehicleTypes) - keep both in sync.
///
/// Round 1 lists motor vehicles that carry passengers on a permit.
/// Not listed yet: boats/ferries, cycle rickshaws, bike taxis.
enum VehicleType {
  bus('bus', 'Bus / minibus', 'बस / मिनी बस', 40),
  jeep('jeep', 'Shared jeep (Sumo, Bolero, trekker)', 'शेयर जीप (सूमो, बोलेरो, ट्रेकर)', 10),
  van('van', 'Van (Magic, Vikram, Winger)', 'वैन (मैजिक, विक्रम, विंगर)', 8),
  auto('auto', 'Auto / tempo', 'ऑटो / टेम्पो', 6),
  erickshaw('erickshaw', 'E-rickshaw / toto', 'ई-रिक्शा / टोटो', 5),
  other('other', 'Other', 'अन्य', 6);

  const VehicleType(this.value, this.labelEn, this.labelHi, this.defaultSeats);

  final String value;
  final String labelEn;
  final String labelHi;
  final int defaultSeats;

  String label(S s) => s.isHindi ? labelHi : labelEn;

  static VehicleType fromValue(String? value) => VehicleType.values.firstWhere(
    (t) => t.value == value,
    orElse: () => VehicleType.other,
  );
}
