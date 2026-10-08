/// Who put a trip into the app.
///
/// - [driver]: the driver of that vehicle. Only these count as verified.
/// - [traveller]: somebody who knows the route and added it. Shown in
///   search, clearly labelled as not confirmed by a driver.
/// - [admin]: seeded by Ibtidaa Tech, for example from a published
///   transport-authority timetable. Also labelled.
///
/// The names are stored in Firestore as written here, and firestore.rules
/// checks against the same three strings.
library;

enum TripSource { driver, traveller, admin }

TripSource tripSourceFrom(String? value) {
  for (final source in TripSource.values) {
    if (source.name == value) return source;
  }
  // Missing or unrecognised counts as unverified. Claiming something is a
  // driver's own posting when we are not sure would be the wrong way round.
  return TripSource.traveller;
}
