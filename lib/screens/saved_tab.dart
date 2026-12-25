import 'package:flutter/material.dart';

import '../data/timetables.dart';
import '../kit/brand.dart';
import '../kit/dates.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/clock.dart';
import '../state.dart';
import 'common.dart';
import 'search_tab.dart';
import 'stop_screen.dart';

/// Saved routes, saved stops and reminders.
class SavedTab extends StatelessWidget {
  const SavedTab({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: gt,
    builder: (BuildContext context, _) {
      final Brand b = Brand.of(context);
      final DateTime now = DateTime.now();
      Widget remove(VoidCallback f) => IconButton(
        tooltip: tr('Remove', 'हटाएँ', 'ہٹائیں'),
        icon: Icon(Icons.close, size: 20, color: b.muted),
        onPressed: f,
      );
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          Text(
            tr('Saved', 'सेव किए हुए', 'محفوظ کیے ہوئے'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          SectionTitle(tr('Routes', 'रूट', 'روٹ')),
          if (gt.favourites.isEmpty)
            Note(
              tr(
                'Tap the star on any search to keep that route here with its next timing.',
                'किसी भी खोज पर तारा दबाएँ, वह रूट अगले समय के साथ यहाँ रहेगा।',
                'کسی بھی تلاش پر تارا دبائیں، وہ روٹ اگلے وقت کے ساتھ یہاں رہے گا۔',
              ),
              icon: Icons.star_border,
            ),
          for (final Route2 r in gt.favourites)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FavouriteCard(
                r,
                key: ValueKey<Route2>(r),
                trailing: remove(() => gt.toggleRoute(r)),
              ),
            ),
          SectionTitle(
            tr('Stops and stations', 'स्टॉप और स्टेशन', 'اسٹاپ اور اسٹیشن'),
          ),
          if (gt.stops.isEmpty)
            Note(
              tr(
                'Tap the star on a stop to keep its board here.',
                'किसी स्टॉप पर तारा दबाएँ, उसका बोर्ड यहाँ रहेगा।',
                'کسی اسٹاپ پر تارا دبائیں، اس کا بورڈ یہاں رہے گا۔',
              ),
              icon: Icons.star_border,
            ),
          for (final SavedStop s in gt.stops)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 2, 4),
                onTap: () =>
                    push(context, StopScreen(name: s.name, city: s.city)),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            s.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            Timetables.instance.city(s.city)?.name ?? '',
                            style: TextStyle(color: b.muted, fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                    remove(() => gt.toggleStop(s)),
                  ],
                ),
              ),
            ),
          SectionTitle(tr('Reminders', 'रिमाइंडर', 'یاد دہانیاں')),
          if (gt.reminders.isEmpty)
            Note(
              tr(
                'Open any timing and tap "Remind me". It rings even with the app closed and no internet.',
                'कोई भी समय खोलें और "याद दिलाएँ" दबाएँ। ऐप बंद हो और इंटरनेट न हो, तब भी याद दिलाएगा।',
                'کوئی بھی وقت کھولیں اور "یاد دلائیں" دبائیں۔ ایپ بند ہو اور انٹرنیٹ نہ ہو، تب بھی یاد دلائے گا۔',
              ),
              icon: Icons.notifications_none,
            ),
          for (final Reminder r in gt.reminders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 2, 8),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            r.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Note(
                            <String>[
                              clock(r.minute),
                              tr(
                                '${duration(r.before)} before',
                                '${duration(r.before)} पहले',
                                '${duration(r.before)} پہلے',
                              ),
                              if (r.days.isEmpty)
                                r.next(now) == null
                                    ? tr('done', 'हो चुका', 'ہو چکا')
                                    : '${r.date.day} ${mon3(r.date)}'
                              else if (r.days.length == 7)
                                S.of(context).daily
                              else
                                r.days
                                    .map(
                                      (int d) =>
                                          S.of(context).weekdaysShort[d - 1],
                                    )
                                    .join(', '),
                            ].join(' · '),
                          ),
                        ],
                      ),
                    ),
                    remove(() => gt.removeReminder(r)),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
