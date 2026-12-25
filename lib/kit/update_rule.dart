// When to remind about an update and when to lock. Pure Dart.

/// Days an update can be skipped before the app locks.
const int kUpdateGraceDays = 7;

enum UpdateStep { none, remind, lock }

/// What the phone remembers between checks.
class UpdateMemory {
  /// App version (build number) the wait was counted for.
  final int installed;
  final DateTime firstSeen;
  final DateTime? reminded;
  const UpdateMemory(this.installed, this.firstSeen, [this.reminded]);

  List<int> toJson() => <int>[
    installed,
    firstSeen.millisecondsSinceEpoch,
    reminded?.millisecondsSinceEpoch ?? 0,
  ];
  static UpdateMemory? from(dynamic j) {
    if (j is! List || j.length != 3 || j.any((dynamic e) => e is! int)) {
      return null;
    }
    DateTime at(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
    final List<int> v = j.cast<int>();
    return UpdateMemory(v[0], at(v[1]), v[2] == 0 ? null : at(v[2]));
  }
}

/// Call only when the Play Store says an update is waiting.
///
/// The seven days start when this phone first sees an update for the version
/// it is running, so nobody is locked out without having been reminded.
({UpdateStep step, int daysLeft, UpdateMemory memory}) updateStep(
  UpdateMemory? old, {
  required int installed,
  required DateTime now,
}) {
  UpdateMemory m = old != null && old.installed == installed
      ? old
      : UpdateMemory(installed, now);
  // The phone's clock was moved back: start again rather than wait forever.
  if (m.firstSeen.isAfter(now)) m = UpdateMemory(installed, now);
  final int left = kUpdateGraceDays - now.difference(m.firstSeen).inDays;
  if (left <= 0) return (step: UpdateStep.lock, daysLeft: 0, memory: m);
  final DateTime? r = m.reminded;
  // One reminder a day is enough.
  final bool today =
      r != null &&
      r.year == now.year &&
      r.month == now.month &&
      r.day == now.day;
  return (
    step: today ? UpdateStep.none : UpdateStep.remind,
    daysLeft: left,
    memory: m,
  );
}
