/// How far a timing that people added can be relied on. Pure Dart.
library;

import '../models/trip.dart';

/// Timings nobody has confirmed for this long are marked as old.
const int kOldAfterDays = 90;

enum Trust {
  /// Most people say it is wrong.
  doubtful,

  /// Nobody has confirmed it for three months.
  old,

  /// Nobody has confirmed it yet.
  fresh,

  /// One or two people confirmed it lately.
  some,

  /// Three or more people confirmed it lately, and few disagree.
  good,
}

Trust trustOf(Trip t, DateTime now) {
  final int ok = t.okCount, bad = t.wrongCount;
  if (bad >= 2 && bad > ok) return Trust.doubtful;
  final DateTime? seen = t.lastOkAt ?? t.updatedAt;
  if (seen != null && now.difference(seen).inDays >= kOldAfterDays)
    return Trust.old;
  if (ok >= 3 && ok >= bad * 4) return Trust.good;
  return ok > 0 ? Trust.some : Trust.fresh;
}

/// Share of people who said it is right, or null while too few have spoken.
int? reliability(Trip t) {
  final int n = t.okCount + t.wrongCount;
  return n < 3 ? null : (t.okCount * 100 / n).round();
}

/// Points for helping others. Shown only to the person themselves.
int pointsFor({
  required int routes,
  required int confirms,
  required int fixes,
}) => routes * 10 + confirms * 2 + fixes * 5;
