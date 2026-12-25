import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../data/timetables.dart';
import '../engine/pack.dart';
import '../kit/brand.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../models/area.dart';
import '../state.dart';
import '../widgets/area_picker.dart';
import 'common.dart';

/// What to call the chosen place: "Mumbai", "Sitamarhi, Bihar" or neither.
String placeTitle() =>
    Timetables.instance.city(gt.city)?.name ??
    (gt.area.isComplete
        ? gt.area.label
        : tr('Choose your place', 'अपनी जगह चुनें', 'اپنی جگہ چنیں'));

/// Choose a city with a timetable, a district, or both.
class CityScreen extends StatefulWidget {
  const CityScreen({super.key});
  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen> {
  String _q = '';
  bool _finding = false;

  Future<void> _find() async {
    setState(() => _finding = true);
    final Position? p = await locate(ask: true);
    if (!mounted) return;
    setState(() => _finding = false);
    if (p == null) {
      toast(
        context,
        tr(
          'Location is off or not allowed.',
          'लोकेशन बंद है या अनुमति नहीं है।',
          'لوکیشن بند ہے یا اجازت نہیں ہے۔',
        ),
      );
      return;
    }
    final City? c = Timetables.instance.nearest(p.latitude, p.longitude);
    if (c == null) {
      toast(
        context,
        tr(
          'No city timetable near you yet. Choose your district instead.',
          'आपके पास अभी कोई शहर का टाइमटेबल नहीं है। अपना ज़िला चुनें।',
          'آپ کے پاس ابھی کسی شہر کا ٹائم ٹیبل نہیں ہے۔ اپنا ضلع چنیں۔',
        ),
      );
      return;
    }
    gt.setPlace(city: c.id);
    Navigator.pop(context);
  }

  Future<void> _district() async {
    final Area? a = await AreaPickerPage.open(context, gt.area, '');
    if (a == null || !a.isComplete || !mounted) return;
    gt.setPlace(area: a);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final String q = _q.trim().toLowerCase();
    final List<City> list = <City>[
      for (final City c in Timetables.instance.cities)
        if (q.isEmpty ||
            '${c.en} ${c.hi} ${c.ur} ${c.state}'.toLowerCase().contains(q))
          c,
    ];
    return ToolPage(
      title: tr('Your place', 'आपकी जगह', 'آپ کی جگہ'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          OutlinedButton.icon(
            onPressed: _finding ? null : _find,
            icon: const Icon(Icons.my_location),
            label: Text(
              _finding
                  ? tr('Looking', 'खोज रहे हैं', 'تلاش جاری ہے')
                  : tr('Find my city', 'मेरा शहर खोजें', 'میرا شہر تلاش کریں'),
            ),
          ),
          SectionTitle(
            tr(
              'Village, town or district',
              'गाँव, कस्बा या ज़िला',
              'گاؤں، قصبہ یا ضلع',
            ),
          ),
          Panel(
            onTap: _district,
            child: Row(
              children: <Widget>[
                const Icon(Icons.map_outlined),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    gt.area.isComplete
                        ? gt.area.label
                        : tr(
                            'Choose state and district',
                            'राज्य और ज़िला चुनें',
                            'ریاست اور ضلع چنیں',
                          ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Note(
            tr(
              'Shows the e-rickshaws, autos, jeeps and buses that people have added there.',
              'वहाँ लोगों ने जो ई-रिक्शा, ऑटो, जीप और बसें जोड़ी हैं, वे दिखेंगी।',
              'وہاں لوگوں نے جو ای رکشا، آٹو، جیپ اور بسیں جوڑی ہیں، وہ دکھیں گی۔',
            ),
          ),
          SectionTitle(
            tr('City timetables', 'शहरों के टाइमटेबल', 'شہروں کے ٹائم ٹیبل'),
          ),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: tr('Search a city', 'शहर खोजें', 'شہر تلاش کریں'),
            ),
            onChanged: (String v) => setState(() => _q = v),
          ),
          const SizedBox(height: 10),
          for (final City c in list)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: Text(
                c.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Row(
                children: <Widget>[
                  for (final Kind k in Kind.values)
                    if (Timetables.instance.kindsOf(c.id).contains(k))
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: 10,
                          top: 2,
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              kindIcon(k),
                              size: 15,
                              color: Brand.of(context).muted,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              kindName(k),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
              trailing: c.id == gt.city ? const Icon(Icons.check_circle) : null,
              onTap: () {
                gt.setPlace(city: c.id);
                Navigator.pop(context);
              },
            ),
          if (gt.city.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                gt.setPlace(city: '');
                Navigator.pop(context);
              },
              child: Text(
                tr(
                  'My place is not in this list',
                  'मेरी जगह इस सूची में नहीं है',
                  'میری جگہ اس فہرست میں نہیں ہے',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
