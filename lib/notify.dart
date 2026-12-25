// "Leave now" reminders. Android keeps them, so they come with the app closed
// and without internet.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import 'l10n/strings.dart';
import 'logic/clock.dart';
import 'native.dart';
import 'state.dart';

class Notify {
  static final FlutterLocalNotificationsPlugin _p =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      zones.initializeTimeZones();
      try {
        tz.setLocalLocation(
          tz.getLocation(await Native.zone() ?? 'Asia/Kolkata'),
        );
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      }
      await _p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat'),
        ),
      );
      _ready = true;
    } catch (_) {
      // No reminders on this phone; everything else works.
    }
  }

  /// True when Android will show reminders. Asks once if [ask].
  static Future<bool> allowed({bool ask = false}) async {
    if (!_ready) return kIsWeb;
    try {
      final AndroidFlutterLocalNotificationsPlugin? a = _p
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (a == null) return false;
      if (await a.areNotificationsEnabled() ?? false) return true;
      return ask && (await a.requestNotificationsPermission() ?? false);
    } catch (_) {
      return false;
    }
  }

  /// Whether reminders can come to the minute. If not, and [ask], opens the
  /// phone's own setting for it. Until then they may be a few minutes late.
  static Future<bool> exact({bool ask = false}) async {
    if (!_ready) return true;
    try {
      final AndroidFlutterLocalNotificationsPlugin? a = _p
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (a == null) return true;
      if (await a.canScheduleExactNotifications() ?? true) return true;
      return ask && (await a.requestExactAlarmsPermission() ?? false);
    } catch (_) {
      return true;
    }
  }

  static NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      'leave',
      tr('Time to leave', 'निकलने का समय', 'نکلنے کا وقت'),
      channelDescription: tr(
        'Reminders you set for a bus, train or metro',
        'बस, ट्रेन या मेट्रो के लिए आपके रिमाइंडर',
        'بس، ٹرین یا میٹرو کے لیے آپ کی یاد دہانیاں',
      ),
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
    ),
  );

  static int _id(Reminder r, int day) => r.id * 10 + day;

  static Future<void> set(Reminder r) async {
    await clear(r);
    if (!_ready) return;
    final DateTime now = DateTime.now();
    final AndroidScheduleMode mode = await exact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    for (final int d in r.days.isEmpty ? <int>[0] : r.days) {
      final DateTime? at = Reminder(
        id: r.id,
        title: r.title,
        minute: r.minute,
        before: r.before,
        days: d == 0 ? const <int>[] : <int>[d],
        date: r.date,
      ).next(now);
      if (at == null) continue;
      try {
        await _p.zonedSchedule(
          id: _id(r, d),
          title: tr('Leave now', 'अब निकलें', 'اب نکلیں'),
          body: '${r.title} · ${clock(r.minute)}',
          scheduledDate: tz.TZDateTime.from(at, tz.local),
          notificationDetails: _details,
          androidScheduleMode: mode,
          matchDateTimeComponents: d == 0
              ? null
              : DateTimeComponents.dayOfWeekAndTime,
        );
      } catch (_) {
        // Nothing more to try.
      }
    }
  }

  static Future<void> clear(Reminder r) async {
    if (!_ready) return;
    for (int d = 0; d <= 7; d++) {
      try {
        await _p.cancel(id: _id(r, d));
      } catch (_) {}
    }
  }
}
