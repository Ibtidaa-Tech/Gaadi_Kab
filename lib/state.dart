/// What this phone remembers: city, saved routes and stops, searches,
/// reminders and trusted people. Nothing here leaves the phone.
library;

import 'package:flutter/foundation.dart';

import 'kit/store.dart';
import 'models/area.dart';
import 'notify.dart';

class Route2 {
  const Route2(this.from, this.to, this.city);
  final String from, to, city;
  Map<String, String> toJson() => <String, String>{
    'f': from,
    't': to,
    'c': city,
  };
  static Route2? of(dynamic j) =>
      j is Map && j['f'] is String && j['t'] is String
      ? Route2(
          j['f'] as String,
          j['t'] as String,
          j['c'] is String ? j['c'] as String : '',
        )
      : null;
  @override
  bool operator ==(Object o) =>
      o is Route2 && o.from == from && o.to == to && o.city == city;
  @override
  int get hashCode => Object.hash(from, to, city);
}

class SavedStop {
  const SavedStop(this.name, this.city);
  final String name, city;
  Map<String, String> toJson() => <String, String>{'n': name, 'c': city};
  static SavedStop? of(dynamic j) =>
      j is Map && j['n'] is String && j['c'] is String
      ? SavedStop(j['n'] as String, j['c'] as String)
      : null;
  @override
  bool operator ==(Object o) =>
      o is SavedStop && o.name == name && o.city == city;
  @override
  int get hashCode => Object.hash(name, city);
}

/// "Leave now" before a vehicle that goes at [minute]. [days] empty = once.
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.minute,
    required this.before,
    required this.days,
    required this.date,
  });
  final int id, minute, before;
  final String title;
  final List<int> days;

  /// Midnight of the day, for a reminder that rings once.
  final DateTime date;

  Map<String, Object> toJson() => <String, Object>{
    'i': id,
    'x': title,
    'm': minute,
    'b': before,
    'd': days,
    'on': date.millisecondsSinceEpoch, //
  };
  static Reminder? of(dynamic j) {
    if (j is! Map) return null;
    try {
      return Reminder(
        id: j['i'] as int,
        title: j['x'] as String,
        minute: j['m'] as int,
        before: j['b'] as int,
        days: (j['d'] as List<dynamic>).cast<int>(),
        date: DateTime.fromMillisecondsSinceEpoch(j['on'] as int),
      );
    } catch (_) {
      return null;
    }
  }

  DateTime ringOn(DateTime day) =>
      DateTime(day.year, day.month, day.day, 0, minute - before);

  /// When it rings next, or null when a single reminder is over.
  DateTime? next(DateTime now) {
    if (days.isEmpty) {
      final DateTime t = ringOn(date);
      return t.isAfter(now) ? t : null;
    }
    for (int i = 0; i < 9; i++) {
      final DateTime d = DateTime(now.year, now.month, now.day + i);
      if (days.contains(d.weekday) && ringOn(d).isAfter(now)) return ringOn(d);
    }
    return null;
  }
}

class Person {
  const Person(this.name, this.phone);
  final String name, phone;
  Map<String, String> toJson() => <String, String>{'n': name, 'p': phone};
  static Person? of(dynamic j) =>
      j is Map && j['n'] is String && j['p'] is String
      ? Person(j['n'] as String, j['p'] as String)
      : null;
}

class AppState extends ChangeNotifier {
  /// Id of the chosen city, or '' when the person's place has no timetable.
  String city = '';

  /// State and district whose people-added routes the home screen lists.
  Area area = Area.empty;
  bool chosen = false;
  List<Route2> favourites = <Route2>[], recent = <Route2>[];
  List<SavedStop> stops = <SavedStop>[];
  List<Reminder> reminders = <Reminder>[];
  List<Person> people = <Person>[];

  static List<T> _list<T>(String key, T? Function(dynamic) read) => <T>[
    for (final dynamic x in Store.json(key, <dynamic>[]) as List<dynamic>)
      ?read(x),
  ];

  void load() {
    city = Store.str('gt.city') ?? '';
    area = Area(
      state: Store.str('gt.state') ?? '',
      district: Store.str('gt.district') ?? '',
    );
    chosen = Store.flag('gt.chosen');
    favourites = _list('gt.favourites', Route2.of);
    recent = _list('gt.recent', Route2.of);
    stops = _list('gt.stops', SavedStop.of);
    reminders = _list('gt.reminders', Reminder.of);
    people = _list('gt.people', Person.of);
    notifyListeners();
  }

  void setPlace({String? city, Area? area}) {
    this.city = city ?? this.city;
    this.area = area ?? this.area;
    chosen = true;
    Store.put('gt.city', this.city);
    Store.put('gt.state', this.area.state);
    Store.put('gt.district', this.area.district);
    Store.put('gt.chosen', true);
    notifyListeners();
  }

  void searched(Route2 r) {
    recent = <Route2>[
      r,
      ...recent.where((Route2 x) => x != r),
    ].take(8).toList();
    Store.putJson('gt.recent', recent);
    notifyListeners();
  }

  void clearRecent() {
    recent = <Route2>[];
    Store.putJson('gt.recent', recent);
    notifyListeners();
  }

  void toggleRoute(Route2 r) {
    favourites = favourites.contains(r)
        ? (favourites.toList()..remove(r))
        : <Route2>[...favourites, r];
    Store.putJson('gt.favourites', favourites);
    notifyListeners();
  }

  void toggleStop(SavedStop s) {
    stops = stops.contains(s)
        ? (stops.toList()..remove(s))
        : <SavedStop>[...stops, s];
    Store.putJson('gt.stops', stops);
    notifyListeners();
  }

  void _saveReminders() {
    Store.putJson('gt.reminders', reminders);
    notifyListeners();
  }

  Future<void> addReminder(Reminder r) async {
    reminders = <Reminder>[...reminders, r];
    _saveReminders();
    await Notify.set(r);
  }

  Future<void> removeReminder(Reminder r) async {
    reminders = <Reminder>[
      for (final Reminder x in reminders)
        if (x.id != r.id) x,
    ];
    _saveReminders();
    await Notify.clear(r);
  }

  /// Sets every reminder again (after a restore) and drops the ones that are over.
  Future<void> rearm() async {
    final DateTime now = DateTime.now();
    final int before = reminders.length;
    reminders = <Reminder>[
      for (final Reminder r in reminders)
        if (r.next(now) != null) r,
    ];
    if (reminders.length != before) _saveReminders();
    for (final Reminder r in reminders) {
      await Notify.set(r);
    }
  }

  void savePeople(List<Person> p) {
    people = p;
    Store.putJson('gt.people', people);
    notifyListeners();
  }
}

final AppState gt = AppState();
