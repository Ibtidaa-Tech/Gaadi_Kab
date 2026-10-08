/// Place-name matching.
///
/// Drivers type place names as free text, so search matches on a
/// normalised key: lower-case, with spaces, punctuation and symbols removed.
/// "Pupri", " pupri ", "PU-PRI" all become "pupri".
/// Latin letters, digits and Devanagari are kept, so "पुपरी" stays "पुपरी".
/// Known limit: "Pupri" and "पुपरी" are different keys (different scripts).
library;

final RegExp _notKeyChars = RegExp(r'[^a-z0-9ऀ-ॿ]');

String placeKey(String input) =>
    input.trim().toLowerCase().replaceAll(_notKeyChars, '');

/// The key stored in a trip's `pairKeys` for travelling [fromKey] -> [toKey].
String pairKey(String fromKey, String toKey) => '$fromKey>$toKey';

/// Every ordered pair of stops (earlier stop -> later stop) on a route.
/// A search for A -> B finds the trip if A comes before B on it.
/// 12 stops -> at most 66 pairs.
List<String> pairKeysFor(List<String> stopKeys) {
  final pairs = <String>{};
  for (var i = 0; i < stopKeys.length; i++) {
    for (var j = i + 1; j < stopKeys.length; j++) {
      final a = stopKeys[i];
      final b = stopKeys[j];
      if (a.isEmpty || b.isEmpty || a == b) continue;
      pairs.add(pairKey(a, b));
    }
  }
  return pairs.toList();
}

/// Search key for a traveller's "from" and "to" text.
String searchPairKey(String from, String to) =>
    pairKey(placeKey(from), placeKey(to));

/// The key stored in a trip's `districtKeys` for one state + district:
/// "bihar|sitamarhi". Empty when either part is missing, so an incomplete
/// area never produces a key that something could accidentally match.
///
/// Every stop's district goes in the array, not only the first one — a route
/// from the next district that passes through yours has to appear when
/// somebody browses your district.
String districtKey(String state, String district) {
  final s = placeKey(state);
  final d = placeKey(district);
  return (s.isEmpty || d.isEmpty) ? '' : '$s|$d';
}

/// Every district a route touches, in stop order, without repeats.
List<String> districtKeysFor(List<String> keys) {
  final seen = <String>{};
  for (final key in keys) {
    if (key.isNotEmpty) seen.add(key);
  }
  return seen.toList();
}

/// Vehicle numbers are stored upper-case with spaces and dashes removed:
/// "br 06 pa-1234" -> "BR06PA1234".
String normaliseVehicleNumber(String input) =>
    input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

final RegExp vehicleNumberPattern = RegExp(r'^[A-Z0-9]{6,12}$');

/// Indian mobile: 10 digits starting 6-9. Accepts "+91 98765 43210" etc.
/// Returns the 10 digits, or null if invalid.
String? normaliseIndianMobile(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits) ? digits : null;
}
