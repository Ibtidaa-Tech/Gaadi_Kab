/// Pure summaries of traveller activity, shown on the trip details screen.
/// No widgets or Firebase calls, so they're covered by test/round3_test.dart.
library;

import '../models/activity.dart';

/// "3 waiting at Pupri, latest 8:10".
class ReportGroup {
  const ReportGroup({
    required this.kind,
    required this.place,
    required this.count,
    required this.latest,
  });

  final ReportKind kind;
  final String place;
  final int count;
  final DateTime? latest;
}

/// Groups reports by (kind, stop), newest group first.
List<ReportGroup> summarizeReports(List<PassengerReport> reports) {
  final map = <String, List<PassengerReport>>{};
  for (final r in reports) {
    map.putIfAbsent('${r.kind.name}|${r.stopIndex}', () => []).add(r);
  }
  final groups = <ReportGroup>[];
  for (final list in map.values) {
    DateTime? latest;
    for (final r in list) {
      final at = r.at;
      if (at != null && (latest == null || at.isAfter(latest))) latest = at;
    }
    groups.add(
      ReportGroup(
        kind: list.first.kind,
        place: list.first.place,
        count: list.length,
        latest: latest,
      ),
    );
  }
  groups.sort((a, b) {
    final la = a.latest;
    final lb = b.latest;
    if (la == null && lb == null) return 0;
    if (la == null) return 1;
    if (lb == null) return -1;
    return lb.compareTo(la);
  });
  return groups;
}

class JoinSummary {
  const JoinSummary({
    required this.totalPeople,
    required this.byPlace,
    required this.sharedMale,
    required this.sharedFemale,
    required this.sharedGroups,
  });

  final int totalPeople;

  /// Place name -> people boarding there, in stop order.
  final Map<String, int> byPlace;

  /// Only from passengers who chose to show it (see JoinIntent).
  final int sharedMale;
  final int sharedFemale;
  final int sharedGroups;
}

JoinSummary summarizeJoins(List<JoinIntent> joins) {
  final sorted = [...joins]..sort((a, b) => a.stopIndex - b.stopIndex);
  final byPlace = <String, int>{};
  var total = 0;
  var male = 0;
  var female = 0;
  var groups = 0;
  for (final j in sorted) {
    total += j.people;
    byPlace[j.place] = (byPlace[j.place] ?? 0) + j.people;
    if (j.showGender) {
      male += j.male ?? 0;
      female += j.female ?? 0;
      groups++;
    }
  }
  return JoinSummary(
    totalPeople: total,
    byPlace: byPlace,
    sharedMale: male,
    sharedFemale: female,
    sharedGroups: groups,
  );
}

class FareSummary {
  const FareSummary({
    required this.count,
    required this.min,
    required this.max,
    required this.median,
  });

  final int count;
  final int min;
  final int max;
  final int median;
}

/// Summary of fares for one stretch (or null if nobody reported it).
FareSummary? summarizeFares(List<FareReport> fares) {
  if (fares.isEmpty) return null;
  final amounts = fares.map((f) => f.amount).toList()..sort();
  final n = amounts.length;
  final median = n.isOdd
      ? amounts[n ~/ 2]
      : ((amounts[n ~/ 2 - 1] + amounts[n ~/ 2]) / 2).round();
  return FareSummary(
    count: n,
    min: amounts.first,
    max: amounts.last,
    median: median,
  );
}

/// Fares grouped by stretch ("Pupri → Madhubani"), most-reported first.
Map<String, FareSummary> faresByStretch(List<FareReport> fares) {
  final groups = <String, List<FareReport>>{};
  for (final f in fares) {
    groups.putIfAbsent('${f.fromPlace} → ${f.toPlace}', () => []).add(f);
  }
  final entries = groups.entries.toList()
    ..sort((a, b) => b.value.length - a.value.length);
  return {for (final e in entries) e.key: summarizeFares(e.value)!};
}
