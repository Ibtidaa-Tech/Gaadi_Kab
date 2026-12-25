import 'dart:async';

import 'package:flutter/material.dart';

import '../data/timetables.dart';
import '../kit/shell.dart';
import '../kit/store.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../services/config_service.dart';
import '../state.dart';
import 'add_tab.dart';
import 'city_screen.dart';
import 'driver/driver_gate.dart';
import 'legal/account_screen.dart';
import 'nearby_tab.dart';
import 'safety_tab.dart';
import 'saved_tab.dart';
import 'search_tab.dart';
import 'timetables_screen.dart';
import 'trains_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  void _go(int i) => setState(() => _tab = i);

  @override
  void initState() {
    super.initState();
    if (gt.city.isNotEmpty) {
      // Ready before the first search.
      unawaited(
        Timetables.instance.network(gt.city).then((_) {}, onError: (_) {}),
      );
      unawaited(Timetables.instance.refresh(gt.city));
    }
    if (!gt.chosen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) push(context, const CityScreen());
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(<Listenable>[
      ConfigService.instance.driversOn,
      appLang,
    ]),
    builder: (BuildContext context, _) => BrandShell(
      menu: <NavItem>[
        NavItem(Icons.search, tr('Search', 'खोजें', 'تلاش'), () => _go(0)),
        NavItem(
          Icons.near_me_outlined,
          tr('Near you', 'आपके पास', 'آپ کے پاس'),
          () => _go(1),
        ),
        NavItem(
          Icons.star_border,
          tr(
            'Saved and reminders',
            'सेव किए हुए और रिमाइंडर',
            'محفوظ کیے ہوئے اور یاد دہانیاں',
          ),
          () => _go(2),
        ),
        NavItem(
          Icons.add_road,
          tr(
            'Add and check routes',
            'रूट जोड़ें और जाँचें',
            'روٹ جوڑیں اور جانچیں',
          ),
          () => _go(3),
        ),
        NavItem(
          Icons.shield_outlined,
          tr('Safety', 'सुरक्षा', 'حفاظت'),
          () => _go(4),
        ),
        NavItem(
          Icons.format_list_bulleted,
          tr('All timetables', 'सभी टाइमटेबल', 'تمام ٹائم ٹیبل'),
          () => push(context, const TimetablesScreen()),
        ),
        NavItem(
          Icons.train,
          tr(
            'Long-distance trains',
            'लंबी दूरी की ट्रेनें',
            'لمبی دوری کی ٹرینیں',
          ),
          () => push(context, const TrainsScreen()),
        ),
        if (ConfigService.instance.driversOn.value)
          NavItem(
            Icons.directions_bus_outlined,
            S.of(context).forDrivers,
            () => push(context, const DriverGate()),
          ),
        NavItem(
          Icons.person_outline,
          tr('Account and sources', 'अकाउंट और स्रोत', 'اکاؤنٹ اور ذرائع'),
          () => push(context, const AccountScreen()),
        ),
      ],
      extraSettings: <Widget>[
        SectionTitle(tr('Internet', 'इंटरनेट', 'انٹرنیٹ')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            tr(
              'Use less data',
              'कम डेटा इस्तेमाल करें',
              'کم ڈیٹا استعمال کریں',
            ),
            style: const TextStyle(fontSize: 15.5),
          ),
          subtitle: Text(
            tr(
              'No weather, no timetable updates, and routes already seen are not loaded again',
              'मौसम और टाइमटेबल अपडेट नहीं, और देखे हुए रूट फिर से नहीं आते',
              'موسم اور ٹائم ٹیبل اپ ڈیٹ نہیں، اور دیکھے ہوئے روٹ پھر سے نہیں آتے',
            ),
          ),
          value: settings.lowData,
          onChanged: (bool v) => settings.update((Settings s) => s.lowData = v),
        ),
      ],
      // A new language starts the page again in that language.
      body: KeyedSubtree(
        key: ValueKey<(int, AppLang)>((_tab, appLang.value)),
        child: switch (_tab) {
          0 => const SearchTab(),
          1 => const NearbyTab(),
          2 => const SavedTab(),
          3 => const AddTab(),
          _ => const SafetyTab(),
        },
      ),
      bottomNav: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _go,
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const Icon(Icons.search),
            label: tr('Search', 'खोजें', 'تلاش'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.near_me_outlined),
            label: tr('Nearby', 'पास में', 'پاس میں'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.star_border),
            label: tr('Saved', 'सेव', 'محفوظ'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_road),
            label: tr('Add', 'जोड़ें', 'جوڑیں'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.shield_outlined),
            label: tr('Safety', 'सुरक्षा', 'حفاظت'),
          ),
        ],
      ),
    ),
  );
}
