/// Schedule and time helpers. Pure Dart, no Flutter or Firebase, so they are
/// covered by `flutter test` (test/logic_test.dart).
library;

enum ScheduleKind { daily, once }

enum TimingKind { fixed, whenFull }

ScheduleKind scheduleKindFrom(String? value) =>
    value == 'once' ? ScheduleKind.once : ScheduleKind.daily;

TimingKind timingKindFrom(String? value) =>
    value == 'whenFull' ? TimingKind.whenFull : TimingKind.fixed;

String scheduleKindValue(ScheduleKind k) =>
    k == ScheduleKind.once ? 'once' : 'daily';

String timingKindValue(TimingKind k) =>
    k == TimingKind.whenFull ? 'whenFull' : 'fixed';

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

/// '07:05' -> '7:05 AM', '19:30' -> '7:30 PM'. Invalid input is returned as is.
String displayTime(String? value) {
  final m = minutesOf(value);
  if (m == null) return value ?? '';
  final h24 = m ~/ 60;
  final min = m % 60;
  final suffix = h24 < 12 ? 'AM' : 'PM';
  var h12 = h24 % 12;
  if (h12 == 0) h12 = 12;
  return '$h12:${min.toString().padLeft(2, '0')} $suffix';
}

/// 'YYYY-MM-DD' -> 'DD/MM/YYYY' for display.
String displayDate(String? iso) {
  if (iso == null || iso.length != 10) return iso ?? '';
  return '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}';
}
