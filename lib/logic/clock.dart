/// Times and dates as people read them: 12 or 24 hours, in three languages.
library;

import '../kit/dates.dart';
import '../kit/store.dart';
import '../l10n/strings.dart';
import 'schedule.dart';

/// Minutes after midnight as "7:05 AM" (or "07:05"). Times past midnight wrap.
String clock(int minutes) {
  final int m = minutes % 1440;
  return keep(
    fmtTime(DateTime(2026, 1, 1, m ~/ 60, m % 60), h24: settings.use24h),
  );
}

/// '07:05' as "7:05 AM". Anything else comes back as it is.
String displayTime(String? value) {
  final int? m = minutesOf(value);
  return m == null ? value ?? '' : clock(m);
}

/// '2026-12-25' as "25 Dec 2026".
String displayDate(String? iso) {
  final DateTime? d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? iso ?? '' : fmtDate(d);
}

/// "8 min", "1 h 20 min".
String duration(int minutes) {
  final int m = minutes < 0 ? 0 : minutes;
  if (m < 60) return tr('$m min', '$m मिनट', '$m منٹ');
  final int h = m ~/ 60, r = m % 60;
  if (r == 0) return tr('$h h', '$h घंटे', '$h گھنٹے');
  return tr('$h h $r min', '$h घंटे $r मिनट', '$h گھنٹے $r منٹ');
}

/// "now", "in 8 min", "in 1 h 20 min".
String inTime(int minutes) => minutes <= 0
    ? tr('now', 'अभी', 'ابھی')
    : tr(
        'in ${duration(minutes)}',
        '${duration(minutes)} में',
        '${duration(minutes)} میں',
      );

int nowMinutes([DateTime? at]) {
  final DateTime n = at ?? DateTime.now();
  return n.hour * 60 + n.minute;
}
