import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../kit/brand.dart';
import '../../kit/store.dart';
import '../../l10n/strings.dart';
import '../../services/auth_service.dart';
import '../../services/legal_service.dart';
import 'legal_document_screen.dart';

/// Language, what the app does, and the terms. Stands in front of the app
/// until the current terms are accepted, and comes back when they change.
class WelcomeGate extends StatefulWidget {
  const WelcomeGate({super.key, required this.home});
  final WidgetBuilder home;
  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  @override
  Widget build(BuildContext context) =>
      LegalService.instance.accepted >= kLegalVersion
      ? widget.home(context)
      : WelcomeScreen(onDone: () => setState(() {}));
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  // Somebody who accepted an older version goes straight to the new terms.
  late int _step = LegalService.instance.accepted > 0 ? 2 : 0;
  bool _ticked = false;

  void _accept() {
    LegalService.instance.accept();
    settings.update((Settings s) => s.introDone = true);
    final String? uid = AuthService.instance.currentUser?.uid;
    if (uid != null) LegalService.instance.recordForUser(uid);
    widget.onDone();
  }

  static const TextStyle _white = TextStyle(color: Colors.white, height: 1.35);

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    return Scaffold(
      backgroundColor: kNavy,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Image.asset('assets/full_white.png', height: 40),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) =>
                      SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 20,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: box.maxHeight - 40,
                          ),
                          child: switch (_step) {
                            0 => _language(),
                            1 => _what(),
                            _ => _terms(s),
                          },
                        ),
                      ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
                child: FilledButton(
                  key: const Key('welcome-next'),
                  style: FilledButton.styleFrom(
                    backgroundColor: appInfo.accent,
                    foregroundColor: kInk,
                    disabledBackgroundColor: Colors.white24,
                    disabledForegroundColor: Colors.white70,
                    minimumSize: const Size(0, 52),
                  ),
                  onPressed: _step < 2
                      ? () => setState(() => _step++)
                      : _ticked
                      ? _accept
                      : null,
                  child: Text(
                    _step < 2
                        ? s.continueButton
                        : tr(
                            'Accept and start',
                            'स्वीकार करें और शुरू करें',
                            'قبول کریں اور شروع کریں',
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      t,
      style: _white.copyWith(
        fontSize: 28,
        height: 1.2,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  Widget _language() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Image.asset('assets/app.png', width: 96, height: 96),
        ),
      ),
      const SizedBox(height: 24),
      _title('GaadiTime'),
      Text(
        'Choose your language\nअपनी भाषा चुनें\nاپنی زبان چنیں',
        style: _white.copyWith(fontSize: 17, color: const Color(0xFFD3E1F1)),
      ),
      const SizedBox(height: 22),
      for (final AppLang l in AppLang.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: appLang.value == l ? Colors.white : Colors.white12,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: Key('lang-${l.name}'),
              borderRadius: BorderRadius.circular(10),
              onTap: () => settings.setLang(l),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        kLangNames[l]!,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: appLang.value == l ? kNavy : Colors.white,
                        ),
                      ),
                    ),
                    if (appLang.value == l)
                      const Icon(Icons.check, color: kNavy),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _point(IconData i, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(i, color: appInfo.accent, size: 24),
        const SizedBox(width: 14),
        Expanded(child: Text(t, style: _white.copyWith(fontSize: 16.5))),
      ],
    ),
  );

  Widget _what() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      _title(
        tr(
          'Know when your ride leaves',
          'जानें आपकी गाड़ी कब निकलेगी',
          'جانیں آپ کی گاڑی کب نکلے گی',
        ),
      ),
      _point(
        Icons.subway_outlined,
        tr(
          'Timetables of 18 metros, the Mumbai and Chennai local trains and 5 city bus services are inside the app. They work without internet.',
          '18 मेट्रो, मुंबई और चेन्नई की लोकल ट्रेन और 5 सिटी बस सेवाओं के टाइमटेबल ऐप के अंदर हैं। बिना इंटरनेट के चलते हैं।',
          '18 میٹرو، ممبئی اور چنئی کی لوکل ٹرین اور 5 سٹی بس سروسوں کے ٹائم ٹیبل ایپ کے اندر ہیں۔ انٹرنیٹ کے بغیر چلتے ہیں۔',
        ),
      ),
      _point(
        Icons.electric_rickshaw_outlined,
        tr(
          'E-rickshaws, autos, jeeps and village buses, added and checked by people like you.',
          'ई-रिक्शा, ऑटो, जीप और गाँव की बसें, जिन्हें आप जैसे लोग जोड़ते और जाँचते हैं।',
          'ای رکشا، آٹو، جیپ اور گاؤں کی بسیں، جنھیں آپ جیسے لوگ جوڑتے اور جانچتے ہیں۔',
        ),
      ),
      _point(
        Icons.notifications_active_outlined,
        tr(
          'A reminder when it is time to leave, and one tap to tell family where you are.',
          'निकलने के समय रिमाइंडर, और एक टैप में घर वालों को बताएँ कि आप कहाँ हैं।',
          'نکلنے کے وقت یاد دہانی، اور ایک ٹیپ میں گھر والوں کو بتائیں کہ آپ کہاں ہیں۔',
        ),
      ),
      _point(
        Icons.person_off_outlined,
        tr(
          'No account needed to search. Free, with no ads.',
          'खोजने के लिए अकाउंट ज़रूरी नहीं। मुफ़्त, बिना विज्ञापन।',
          'تلاش کے لیے اکاؤنٹ ضروری نہیں۔ مفت، بغیر اشتہار۔',
        ),
      ),
    ],
  );

  Widget _terms(S s) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      _title(
        LegalService.instance.accepted > 0
            ? s.updatedDocsTitle
            : s.beforeYouStart,
      ),
      _point(
        Icons.schedule,
        tr(
          'Timings are planned or added by people. A vehicle can be late, full or not come at all.',
          'समय पहले से तय हैं या लोगों ने जोड़े हैं। गाड़ी लेट, भरी हुई या बंद हो सकती है।',
          'وقت پہلے سے طے ہیں یا لوگوں نے جوڑے ہیں۔ گاڑی لیٹ، بھری ہوئی یا بند ہو سکتی ہے۔',
        ),
      ),
      _point(
        Icons.domain_disabled_outlined,
        tr(
          'Ibtidaa Tech runs no vehicles, takes no bookings and is not part of any government body.',
          'Ibtidaa Tech कोई गाड़ी नहीं चलाता, बुकिंग नहीं लेता और किसी सरकारी विभाग का हिस्सा नहीं है।',
          'Ibtidaa Tech کوئی گاڑی نہیں چلاتی، بکنگ نہیں لیتی اور کسی سرکاری محکمے کا حصہ نہیں ہے۔',
        ),
      ),
      _point(
        Icons.nightlight_outlined,
        tr(
          'Do not wait alone in an empty place because of a timing here. For a train, exam or hospital, ask locally too.',
          'यहाँ के समय के भरोसे सुनसान जगह पर अकेले इंतज़ार न करें। ट्रेन, परीक्षा या अस्पताल के लिए वहाँ भी पूछ लें।',
          'یہاں کے وقت کے بھروسے سنسان جگہ پر اکیلے انتظار نہ کریں۔ ٹرین، امتحان یا اسپتال کے لیے وہاں بھی پوچھ لیں۔',
        ),
      ),
      _point(
        Icons.public,
        tr(
          'Routes you add can be read by everyone. Your name is not shown. You must be 18 or older to add.',
          'आपके जोड़े रूट सब पढ़ सकते हैं। आपका नाम नहीं दिखता। जोड़ने के लिए उम्र 18 या अधिक होनी चाहिए।',
          'آپ کے جوڑے روٹ سب پڑھ سکتے ہیں۔ آپ کا نام نہیں دکھتا۔ جوڑنے کے لیے عمر 18 یا زیادہ ہونی چاہیے۔',
        ),
      ),
      Wrap(
        spacing: 6,
        children: <Widget>[
          for (final (LegalDoc d, String t) in <(LegalDoc, String)>[
            (LegalDoc.terms, s.readTerms),
            (LegalDoc.privacy, s.readPrivacy),
          ])
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: () => LegalDocumentScreen.open(context, d),
              child: Text(
                t,
                style: const TextStyle(
                  decoration: TextDecoration.underline,
                  decorationColor: Colors.white,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      InkWell(
        key: const Key('accept-box'),
        onTap: () => setState(() => _ticked = !_ticked),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                _ticked ? Icons.check_box : Icons.check_box_outline_blank,
                color: _ticked ? appInfo.accent : Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.acceptCheckbox,
                  style: _white.copyWith(fontSize: 15.5),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
