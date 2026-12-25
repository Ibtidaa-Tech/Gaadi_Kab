import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../kit/brand.dart';
import '../kit/widgets.dart';
import '../l10n/strings.dart';
import '../logic/place_key.dart';
import '../state.dart';
import 'common.dart';

/// Helplines, telling family where you are, and people you trust.
class SafetyTab extends StatelessWidget {
  const SafetyTab({super.key});

  static List<(String, String, String)> get _lines =>
      <(String, String, String)>[
        (
          '181',
          tr('Women', 'महिला', 'خواتین'),
          tr(
            'Help for women, day and night',
            'महिलाओं की मदद, दिन-रात',
            'خواتین کی مدد، دن رات',
          ),
        ),
        (
          '1098',
          tr('Children', 'बच्चे', 'بچے'),
          tr(
            'A child alone, lost or in trouble',
            'अकेला, खोया या परेशान बच्चा',
            'اکیلا، کھویا یا پریشان بچہ',
          ),
        ),
        (
          '139',
          tr('Railway', 'रेलवे', 'ریلوے'),
          tr(
            'On a train or at a station',
            'ट्रेन में या स्टेशन पर',
            'ٹرین میں یا اسٹیشن پر',
          ),
        ),
        (
          '1033',
          tr('Highway', 'राष्ट्रीय राजमार्ग', 'قومی شاہراہ'),
          tr(
            'Accident or breakdown on a national highway',
            'राष्ट्रीय राजमार्ग पर दुर्घटना या खराबी',
            'قومی شاہراہ پر حادثہ یا خرابی',
          ),
        ),
        (
          '14567',
          tr('Elders', 'बुज़ुर्ग', 'بزرگ'),
          tr(
            'Help for senior citizens, 8 AM to 8 PM',
            'वरिष्ठ नागरिकों की मदद, सुबह 8 से रात 8',
            'بزرگ شہریوں کی مدد، صبح 8 سے رات 8',
          ),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final ColorScheme cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: gt,
      builder: (BuildContext context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          Text(
            tr('Safety', 'सुरक्षा', 'حفاظت'),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: cs.error,
              foregroundColor: cs.onError,
              minimumSize: const Size(48, 60),
            ),
            onPressed: () => call('112'),
            icon: const Icon(Icons.call),
            label: Text(
              tr(
                'Emergency: call 112',
                'आपातकाल: 112 पर कॉल',
                'ہنگامی حالت: 112 پر کال',
              ),
              style: const TextStyle(fontSize: 18),
            ),
          ),
          const SizedBox(height: 6),
          Note(
            tr(
              'Police, fire and ambulance.',
              'पुलिस, दमकल और एम्बुलेंस।',
              'پولیس، فائر بریگیڈ اور ایمبولینس۔',
            ),
          ),
          SectionTitle(
            tr(
              'Tell family where you are',
              'घर वालों को बताएँ कि आप कहाँ हैं',
              'گھر والوں کو بتائیں کہ آپ کہاں ہیں',
            ),
          ),
          Panel(
            onTap: () => push(context, const ShareTripScreen()),
            child: Row(
              children: <Widget>[
                const Icon(Icons.shield_outlined),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        tr(
                          'Share my trip',
                          'मेरा सफ़र बताएँ',
                          'میرا سفر بتائیں',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Note(
                        tr(
                          'Vehicle number, route, arrival time and a map link, by WhatsApp or SMS',
                          'गाड़ी नंबर, रूट, पहुँचने का समय और मैप लिंक, WhatsApp या SMS से',
                          'گاڑی نمبر، روٹ، پہنچنے کا وقت اور میپ لنک، WhatsApp یا SMS سے',
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          SectionTitle(
            tr('People you trust', 'भरोसे के लोग', 'بھروسے کے لوگ'),
            trailing: gt.people.length >= 5
                ? null
                : TextButton.icon(
                    onPressed: () => _add(context),
                    icon: const Icon(Icons.add, size: 20),
                    label: Text(tr('Add', 'जोड़ें', 'جوڑیں')),
                  ),
          ),
          if (gt.people.isEmpty)
            Note(
              tr(
                'Add family or friends to call or message them in one tap. Kept only on this phone.',
                'घर वालों या दोस्तों को जोड़ें और एक टैप में कॉल या मैसेज करें। सिर्फ़ इस फ़ोन में रहता है।',
                'گھر والوں یا دوستوں کو جوڑیں اور ایک ٹیپ میں کال یا میسج کریں۔ صرف اس فون میں رہتا ہے۔',
              ),
            ),
          for (final Person p in gt.people)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                p.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(keep(p.phone)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    tooltip: tr('Call', 'कॉल', 'کال'),
                    icon: const Icon(Icons.call_outlined),
                    onPressed: () => call(p.phone),
                  ),
                  IconButton(
                    tooltip: tr('Remove', 'हटाएँ', 'ہٹائیں'),
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => gt.savePeople(
                      gt.people.where((Person x) => x != p).toList(),
                    ),
                  ),
                ],
              ),
            ),
          SectionTitle(
            tr('Other helplines', 'दूसरी हेल्पलाइन', 'دوسری ہیلپ لائن'),
          ),
          for (final (String n, String who, String what) in _lines)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SizedBox(
                width: 62,
                child: Text(
                  n,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    fontFeatures: kTabular,
                  ),
                ),
              ),
              title: Text(
                who,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(what),
              trailing: const Icon(Icons.call_outlined),
              onTap: () => call(n),
            ),
          SectionTitle(
            tr('Before you get in', 'बैठने से पहले', 'بیٹھنے سے پہلے'),
          ),
          for (final (IconData i, String t) in <(IconData, String)>[
            (
              Icons.pin_outlined,
              tr(
                'Note the vehicle number, or send it to someone.',
                'गाड़ी का नंबर नोट करें या किसी को भेज दें।',
                'گاڑی کا نمبر نوٹ کریں یا کسی کو بھیج دیں۔',
              ),
            ),
            (
              Icons.currency_rupee,
              tr(
                'Agree on the fare first.',
                'किराया पहले तय कर लें।',
                'کرایہ پہلے طے کر لیں۔',
              ),
            ),
            (
              Icons.nightlight_outlined,
              tr(
                'Do not wait alone in an empty place because of a timing in this app.',
                'इस ऐप के समय के भरोसे सुनसान जगह पर अकेले इंतज़ार न करें।',
                'اس ایپ کے وقت کے بھروسے سنسان جگہ پر اکیلے انتظار نہ کریں۔',
              ),
            ),
            (
              Icons.groups_outlined,
              tr(
                'Skip a vehicle that is overloaded.',
                'ज़रूरत से ज़्यादा भरी गाड़ी में न बैठें।',
                'ضرورت سے زیادہ بھری گاڑی میں نہ بیٹھیں۔',
              ),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Note(t, icon: i),
            ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final TextEditingController name = TextEditingController(),
        phone = TextEditingController();
    final S s = S.of(context);
    String? problem;
    final Person? p = await showDialog<Person>(
      context: context,
      builder: (BuildContext d) => StatefulBuilder(
        builder: (BuildContext d, StateSetter set) => AlertDialog(
          title: Text(
            tr('Someone you trust', 'भरोसे का व्यक्ति', 'بھروسے کا شخص'),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: name,
                autofocus: true,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: tr('Name', 'नाम', 'نام'),
                ),
              ),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: s.mobileNumber,
                  errorText: problem,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () {
                final String? n = normaliseIndianMobile(phone.text);
                if (n == null || name.text.trim().isEmpty) {
                  set(() => problem = s.invalidMobile);
                } else {
                  Navigator.pop(d, Person(name.text.trim(), '+91$n'));
                }
              },
              child: Text(s.save),
            ),
          ],
        ),
      ),
    );
    if (p != null) gt.savePeople(<Person>[...gt.people, p]);
  }
}

/// A message for family, made here and sent by the person's own apps.
class ShareTripScreen extends StatefulWidget {
  const ShareTripScreen({
    super.key,
    this.route = '',
    this.vehicle = '',
    this.arrives = '',
  });
  final String route, vehicle, arrives;
  @override
  State<ShareTripScreen> createState() => _ShareTripScreenState();
}

class _ShareTripScreenState extends State<ShareTripScreen> {
  late final TextEditingController _route = TextEditingController(
    text: widget.route,
  );
  late final TextEditingController _vehicle = TextEditingController(
    text: widget.vehicle,
  );
  late final TextEditingController _arrives = TextEditingController(
    text: widget.arrives,
  );
  bool _map = true, _busy = false;

  @override
  void dispose() {
    _route.dispose();
    _vehicle.dispose();
    _arrives.dispose();
    super.dispose();
  }

  Future<String> _text() async {
    Position? p;
    if (_map) p = await locate(ask: true);
    return <String>[
      tr(
        'I am travelling now.',
        'मैं अभी सफ़र में हूँ।',
        'میں ابھی سفر میں ہوں۔',
      ),
      if (_route.text.trim().isNotEmpty)
        '${tr('Route', 'रूट', 'روٹ')}: ${_route.text.trim()}',
      if (_vehicle.text.trim().isNotEmpty)
        '${tr('Vehicle', 'गाड़ी', 'گاڑی')}: ${_vehicle.text.trim()}',
      if (_arrives.text.trim().isNotEmpty)
        '${tr('Should reach by', 'पहुँचने का समय', 'پہنچنے کا وقت')}: ${_arrives.text.trim()}',
      if (p != null)
        '${tr('I am here', 'मैं यहाँ हूँ', 'میں یہاں ہوں')}: https://maps.google.com/?q=${p.latitude.toStringAsFixed(5)},${p.longitude.toStringAsFixed(5)}',
    ].join('\n');
  }

  Future<void> _send([Person? to]) async {
    setState(() => _busy = true);
    final String t = await _text();
    if (!mounted) return;
    setState(() => _busy = false);
    if (to == null) {
      await shareText(t);
    } else {
      await openUrl(
        'https://wa.me/${to.phone.replaceAll('+', '')}?text=${Uri.encodeComponent(t)}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget box(TextEditingController c, String label, String hint) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
    );
    return ToolPage(
      title: tr('Share my trip', 'मेरा सफ़र बताएँ', 'میرا سفر بتائیں'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          box(
            _route,
            tr('Where to where', 'कहाँ से कहाँ', 'کہاں سے کہاں'),
            'Pupri → Sitamarhi',
          ),
          box(
            _vehicle,
            tr('Vehicle or number', 'गाड़ी या नंबर', 'گاڑی یا نمبر'),
            'BR06PA1234',
          ),
          box(
            _arrives,
            tr('Should reach by', 'कब तक पहुँचेंगे', 'کب تک پہنچیں گے'),
            '6:30 PM',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              tr(
                'Add where I am now',
                'मैं अभी कहाँ हूँ, यह भी भेजें',
                'میں ابھی کہاں ہوں، یہ بھی بھیجیں',
              ),
            ),
            subtitle: Text(
              tr(
                'A map link of this moment, not live tracking',
                'इस वक़्त का मैप लिंक, लाइव ट्रैकिंग नहीं',
                'اس وقت کا میپ لنک، لائیو ٹریکنگ نہیں',
              ),
            ),
            value: _map,
            onChanged: (bool v) => setState(() => _map = v),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _send,
            icon: const Icon(Icons.send),
            label: Text(
              _busy
                  ? tr('Getting ready', 'तैयार हो रहा है', 'تیار ہو رہا ہے')
                  : tr('Send', 'भेजें', 'بھیجیں'),
            ),
          ),
          for (final Person p in gt.people)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _send(p),
                icon: const Icon(Icons.chat_outlined),
                label: Text(
                  tr(
                    'WhatsApp ${p.name}',
                    '${p.name} को WhatsApp',
                    '${p.name} کو WhatsApp',
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Note(
            tr(
              'GaadiTime keeps none of this. The message goes from your own app.',
              'GaadiTime इसमें से कुछ नहीं रखता। मैसेज आपके अपने ऐप से जाता है।',
              'GaadiTime اس میں سے کچھ نہیں رکھتا۔ میسج آپ کی اپنی ایپ سے جاتا ہے۔',
            ),
            icon: Icons.lock_outline,
          ),
        ],
      ),
    );
  }
}
