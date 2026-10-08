import '../logic/place_key.dart';
import 'area.dart';

/// One suggestion under a place field.
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.area,
    required this.posted,
  });

  final String name;
  final Area area;

  /// true = a place drivers have used in a trip (so search can find vehicles);
  /// false = from the built-in list of towns and districts.
  final bool posted;

  String get key => placeKey(name);

  /// Same place = same name key in the same district.
  String get identity =>
      '$key|${placeKey(area.state)}|${placeKey(area.district)}';
}

/// Posted places first (they lead to real trips), then built-in ones,
/// without duplicates, at most [limit].
List<PlaceSuggestion> mergeSuggestions(
  List<PlaceSuggestion> posted,
  List<PlaceSuggestion> builtIn, {
  int limit = 8,
}) {
  final seen = <String>{};
  final out = <PlaceSuggestion>[];
  for (final s in [...posted, ...builtIn]) {
    if (out.length >= limit) break;
    if (seen.add(s.identity)) out.add(s);
  }
  return out;
}
