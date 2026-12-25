/// Schedule and time helpers. Pure Dart, no Flutter or Firebase, so they are
/// covered by `flutter test` (test/logic_test.dart).
library;

enum ScheduleKind { daily, once }

/// Leaves at a set time, leaves when full, or comes every few minutes.
enum TimingKind { fixed, whenFull, frequent }

ScheduleKind scheduleKindFrom(String? value) =>
    value == 'once' ? ScheduleKind.once : ScheduleKind.daily;

TimingKind timingKindFrom(String? value) =>
    TimingKind.values.asNameMap()[value] ?? TimingKind.fixed;

String scheduleKindValue(ScheduleKind k) =>
    k == ScheduleKind.once ? 'once' : 'daily';

/// 'YYYY-MM-DD' for a local date.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Days use ISO numbering, same as DateTime.weekday: Monday = 1 ... Sunday = 7.
bool runsOnDay({
  required ScheduleKind kind,
  required List<int> days,
  required String? date,
  required DateTime day,
}) {
  return switch (kind) {
    ScheduleKind.daily => days.contains(day.weekday),
    ScheduleKind.once => date == isoDate(day),
  };
}

/// A one-off trip whose date is before [today] is over and hidden from search.
bool isPastOneOff({
  required ScheduleKind kind,
  required String? date,
  required DateTime today,
}) {
  if (kind != ScheduleKind.once || date == null) return false;
  return date.compareTo(isoDate(today)) < 0; // ISO dates sort as strings
}

final RegExp hhmmPattern = RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$');

/// 'HH:mm' from hour/minute.
String hhmm(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// Minutes since midnight for 'HH:mm', or null if not valid.
int? minutesOf(String? value) {
  if (value == null || !hhmmPattern.hasMatch(value)) return null;
  final parts = value.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}
