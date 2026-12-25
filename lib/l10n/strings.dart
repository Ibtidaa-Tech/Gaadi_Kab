import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

/// App languages. Names match the locale codes.
enum AppLang { en, hi, ur }

/// The language of the whole app. Starts as the phone's language.
final ValueNotifier<AppLang> appLang = ValueNotifier<AppLang>(
  switch (PlatformDispatcher.instance.locale.languageCode) {
    'hi' => AppLang.hi,
    'ur' => AppLang.ur,
    _ => AppLang.en,
  },
);

const Map<AppLang, String> kLangNames = <AppLang, String>{
  AppLang.en: 'English',
  AppLang.hi: 'हिंदी',
  AppLang.ur: 'اردو',
};

/// One text in the three languages.
String tr(String en, String hi, String ur) => switch (appLang.value) {
  AppLang.en => en,
  AppLang.hi => hi,
  AppLang.ur => ur,
};

bool get isRtl => appLang.value == AppLang.ur;

/// Keeps a piece of text (a time, a name in another script) in its own
/// direction inside Urdu lines.
String keep(String s) => isRtl ? '\u2068$s\u2069' : s;

/// "Panvel → CSMT", with the arrow pointing the way the line is read.
String fromTo(String a, String b) =>
    isRtl ? '${keep(a)} ← ${keep(b)}' : '$a → $b';

/// Put above MaterialApp so every screen that calls [S.of] rebuilds when the
/// language changes.
class LangScope extends InheritedNotifier<ValueNotifier<AppLang>> {
  const LangScope({
    super.key,
    required ValueNotifier<AppLang> super.notifier,
    required super.child,
  });
}

/// Shared texts. Getters, not string keys, so a typo is a compile error and
/// not a blank label. Texts used on one screen only sit there, in [tr].
class S {
  const S(this.lang);

  final AppLang lang;

  static S of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LangScope>();
    return S(scope?.notifier?.value ?? appLang.value);
  }

  String _p(String en, String hi, String ur) => switch (lang) {
    AppLang.en => en,
    AppLang.hi => hi,
    AppLang.ur => ur,
  };

  List<String> get weekdaysShort => switch (lang) {
    AppLang.en => const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    AppLang.hi => const ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'],
    AppLang.ur => const [
      'پیر',
      'منگل',
      'بدھ',
      'جمعرات',
      'جمعہ',
      'ہفتہ',
      'اتوار',
    ],
  };

  String get retry => _p('Try again', 'फिर से कोशिश करें', 'دوبارہ کوشش کریں');
  String get save => _p('Save', 'सेव करें', 'محفوظ کریں');
  String get cancel => _p('Cancel', 'रद्द करें', 'منسوخ کریں');
  String get edit => _p('Edit', 'बदलें', 'بدلیں');
  String get fieldRequired => _p('Required', 'ज़रूरी है', 'ضروری ہے');
  String get optional => _p('optional', 'वैकल्पिक', 'اختیاری');
  String get somethingWentWrong =>
      _p('Something went wrong.', 'कुछ गड़बड़ हो गई।', 'کچھ گڑبڑ ہو گئی۔');
  String get noPermission => _p(
    'Not allowed. Please sign in again and retry.',
    'अनुमति नहीं मिली। फिर से साइन-इन करके कोशिश करें।',
    'اجازت نہیں ملی۔ دوبارہ سائن اِن کر کے کوشش کریں۔',
  );
  String get searchIndexMissing => _p(
    'Search is being set up. Please try again in a few minutes.',
    'सर्च तैयार हो रही है। कुछ मिनट बाद कोशिश करें।',
    'تلاش تیار ہو رہی ہے۔ کچھ منٹ بعد کوشش کریں۔',
  );
  String get from => _p('From', 'कहाँ से', 'کہاں سے');
  String get to => _p('To', 'कहाँ तक', 'کہاں تک');
  String get placeHint =>
      _p('Town, village or stop', 'शहर, गाँव या स्टॉप', 'شہر، گاؤں یا اسٹاپ');
  String get search => _p('Find timings', 'समय देखें', 'وقت دیکھیں');
  String get swap => _p('Swap', 'अदला-बदली करें', 'ادلا بدلی کریں');
  String get noResults => _p(
    'Nobody has added this route yet.',
    'इस रूट को अभी किसी ने नहीं जोड़ा है।',
    'یہ روٹ ابھی کسی نے نہیں جوڑا ہے۔',
  );
  String get today => _p('Runs today', 'आज चलेगी', 'آج چلے گی');
  String get notToday => _p('Not today', 'आज नहीं', 'آج نہیں');
  String get daily => _p('Every day', 'रोज़', 'روزانہ');
  String get leavesWhenFull =>
      _p('Leaves when full', 'भरने पर निकलती है', 'بھرنے پر نکلتی ہے');
  String usuallyBetween(String a, String b) => _p(
    'usually $a – $b',
    'आमतौर पर $a – $b के बीच',
    'عام طور پر $a سے $b کے درمیان',
  );
  String departsAt(String place, String time) => _p(
    'Leaves $place at $time',
    '$place से $time बजे',
    '$place سے $time بجے',
  );
  String timeNotGivenAt(String place) => _p(
    'Time at $place not given',
    '$place का समय नहीं दिया गया',
    '$place کا وقت نہیں دیا گیا',
  );
  String fareFullRoute(int fare) => _p(
    'Fare (full route): ₹$fare',
    'किराया (पूरा रूट): ₹$fare',
    'کرایہ (پورا روٹ): ₹$fare',
  );
  String get fareNotGiven =>
      _p('Fare not given', 'किराया नहीं दिया गया', 'کرایہ نہیں دیا گیا');
  String seats(int n) => _p('$n seats', '$n सीट', '$n سیٹیں');
  String get stops => _p('Stops', 'रुकने की जगहें', 'رکنے کی جگہیں');
  String get schedule => _p('Schedule', 'कब चलती है', 'کب چلتی ہے');
  String get vehicle => _p('Vehicle', 'गाड़ी', 'گاڑی');
  String get driver => _p('Driver', 'ड्राइवर', 'ڈرائیور');
  String get notes => _p('Notes', 'नोट', 'نوٹ');
  String get postedByDriver => _p(
    'Posted by the driver',
    'ड्राइवर द्वारा डाला गया',
    'ڈرائیور نے خود ڈالا',
  );
  String get tripDetails =>
      _p('Route details', 'रूट की जानकारी', 'روٹ کی تفصیل');
  String get timingsMayChange => _p(
    'Timings are added by people and can change. Ask locally before an important trip.',
    'समय लोगों ने जोड़ा है और बदल सकता है। ज़रूरी सफ़र से पहले वहाँ पूछ लें।',
    'وقت لوگوں نے جوڑا ہے اور بدل سکتا ہے۔ ضروری سفر سے پہلے وہاں پوچھ لیں۔',
  );
  String onDate(String date) => _p('On $date', '$date को', '$date کو');
  String get forDrivers =>
      _p('For drivers', 'ड्राइवरों के लिए', 'ڈرائیوروں کے لیے');
  String get signInTitle =>
      _p('Driver sign-in', 'ड्राइवर साइन-इन', 'ڈرائیور سائن اِن');
  String get signInExplain => _p(
    'Sign in to post your route and timings. Travellers do not need to sign in.',
    'अपना रूट और समय डालने के लिए साइन-इन करें। यात्रियों को साइन-इन की ज़रूरत नहीं है।',
    'اپنا روٹ اور وقت ڈالنے کے لیے سائن اِن کریں۔ مسافروں کو سائن اِن کی ضرورت نہیں۔',
  );
  String get signInWithGoogle => _p(
    'Sign in with Google',
    'Google से साइन-इन करें',
    'Google سے سائن اِن کریں',
  );
  String get signOut => _p('Sign out', 'साइन-आउट', 'سائن آؤٹ');
  String get signInFailed =>
      _p('Sign-in failed.', 'साइन-इन नहीं हो पाया।', 'سائن اِن نہیں ہو سکا۔');
  String get driverProfile =>
      _p('Driver profile', 'ड्राइवर प्रोफ़ाइल', 'ڈرائیور پروفائل');
  String get registerAsDriver => _p(
    'Register as a driver',
    'ड्राइवर के रूप में रजिस्टर करें',
    'ڈرائیور کے طور پر رجسٹر کریں',
  );
  String get yourName => _p('Your name', 'आपका नाम', 'آپ کا نام');
  String get mobileNumber => _p('Mobile number', 'मोबाइल नंबर', 'موبائل نمبر');
  String get mobileHelp => _p(
    'Not shown to travellers.',
    'यात्रियों को नहीं दिखेगा।',
    'مسافروں کو نہیں دکھے گا۔',
  );
  String get invalidMobile => _p(
    'Enter a 10-digit mobile number',
    '10 अंकों का मोबाइल नंबर डालें',
    '10 ہندسوں کا موبائل نمبر ڈالیں',
  );
  String get vehicleType =>
      _p('Vehicle type', 'गाड़ी का प्रकार', 'گاڑی کی قسم');
  String get localName =>
      _p('What people call it locally', 'स्थानीय नाम', 'مقامی نام');
  String get localNameHint => _p(
    'e.g. tempo, magic, toto',
    'जैसे टेम्पो, मैजिक, टोटो',
    'جیسے ٹیمپو، میجک، ٹوٹو',
  );
  String get vehicleNumber => _p('Vehicle number', 'गाड़ी नंबर', 'گاڑی نمبر');
  String get vehicleNumberHint =>
      _p('e.g. BR06PA1234', 'जैसे BR06PA1234', 'جیسے BR06PA1234');
  String get invalidVehicleNumber => _p(
    'Letters and numbers only, 6–12 characters',
    'सिर्फ़ अक्षर और अंक, 6–12 कैरेक्टर',
    'صرف انگریزی حروف اور ہندسے، 6 سے 12',
  );
  String get seatCount =>
      _p('Passenger seats', 'सवारी सीटें', 'سواری کی سیٹیں');
  String get invalidSeats => _p('Enter 1–80', '1–80 डालें', '1 سے 80 تک ڈالیں');
  String get permitConfirm => _p(
    'My vehicle has a commercial permit (yellow number plate) to carry passengers.',
    'मेरी गाड़ी के पास सवारी ढोने का कमर्शियल परमिट (पीली नंबर प्लेट) है।',
    'میری گاڑی کے پاس سواری لے جانے کا کمرشل پرمٹ (پیلی نمبر پلیٹ) ہے۔',
  );
  String get permitRequired => _p(
    'Only vehicles with a passenger permit can be listed.',
    'सिर्फ़ परमिट वाली गाड़ियाँ ही डाली जा सकती हैं।',
    'صرف پرمٹ والی گاڑیاں ڈالی جا سکتی ہیں۔',
  );
  String get profileSaved =>
      _p('Profile saved', 'प्रोफ़ाइल सेव हो गई', 'پروفائل محفوظ ہو گئی');
  String get accountBlocked => _p(
    'Your driver account has been blocked. Contact Ibtidaa Tech.',
    'आपका ड्राइवर अकाउंट रोक दिया गया है। Ibtidaa Tech से संपर्क करें।',
    'آپ کا ڈرائیور اکاؤنٹ روک دیا گیا ہے۔ Ibtidaa Tech سے رابطہ کریں۔',
  );
  String get myTrips => _p('My trips', 'मेरी यात्राएँ', 'میرے روٹ');
  String get noTripsYet => _p(
    'You have not posted any trips yet.',
    'आपने अभी कोई यात्रा नहीं डाली है।',
    'آپ نے ابھی کوئی روٹ نہیں ڈالا۔',
  );
  String get postTrip => _p('Post a trip', 'यात्रा डालें', 'روٹ ڈالیں');
  String get editTrip => _p('Edit trip', 'यात्रा बदलें', 'روٹ بدلیں');
  String get tripSaved =>
      _p('Trip saved', 'यात्रा सेव हो गई', 'روٹ محفوظ ہو گیا');
  String get active => _p('Active', 'चालू', 'چالو');
  String get paused => _p('Paused', 'बंद', 'بند');
  String get pauseTrip => _p(
    'Pause (hide from search)',
    'बंद करें (सर्च से हटाएँ)',
    'بند کریں (تلاش سے ہٹائیں)',
  );
  String get resumeTrip => _p('Resume', 'फिर चालू करें', 'پھر چالو کریں');
  String get route => _p('Route', 'रूट', 'روٹ');
  String get startPlace => _p('Starting place', 'शुरू की जगह', 'شروع کی جگہ');
  String get endPlace => _p('Last place', 'आखिरी जगह', 'آخری جگہ');
  String stopN(int n) => _p('Stop $n', 'स्टॉप $n', 'اسٹاپ $n');
  String get spot => _p('Exact spot', 'सही जगह', 'صحیح جگہ');
  String get spotHint => _p(
    'e.g. bus stand, station chowk',
    'जैसे बस स्टैंड, स्टेशन चौक',
    'جیسے بس اسٹینڈ، اسٹیشن چوک',
  );
  String get addStop => _p(
    'Add a stop in between',
    'बीच में स्टॉप जोड़ें',
    'بیچ میں اسٹاپ جوڑیں',
  );
  String get removeStop => _p('Remove stop', 'स्टॉप हटाएँ', 'اسٹاپ ہٹائیں');
  String get timeAtStop => _p('Time', 'समय', 'وقت');
  String get departureTime =>
      _p('Departure time', 'निकलने का समय', 'نکلنے کا وقت');
  String get pickTime => _p('Pick time', 'समय चुनें', 'وقت چنیں');
  String get howOften => _p('How often', 'कितनी बार', 'کتنی بار');
  String get dailyRoute => _p('Regular route', 'रोज़ का रूट', 'روز کا روٹ');
  String get oneTrip => _p('One trip', 'एक बार', 'ایک بار');
  String get whichDays => _p('Which days', 'किन दिनों', 'کن دنوں');
  String get pickDate => _p('Pick date', 'तारीख चुनें', 'تاریخ چنیں');
  String get timing => _p('Timing', 'समय', 'وقت');
  String get fixedTime => _p('Fixed time', 'तय समय', 'مقررہ وقت');
  String get whenFull => _p('When full', 'भरने पर', 'بھرنے پر');
  String get windowFrom =>
      _p('Usually from', 'आमतौर पर से', 'عام طور پر کب سے');
  String get windowTo => _p('Usually until', 'आमतौर पर तक', 'عام طور پر کب تک');
  String get fare => _p(
    'Fare, first to last place (₹)',
    'किराया, शुरू से आखिर तक (₹)',
    'کرایہ، شروع سے آخر تک (₹)',
  );
  String get notesHint => _p(
    'e.g. extra trips on market day',
    'जैसे हाट के दिन ज़्यादा चक्कर',
    'جیسے بازار کے دن زیادہ چکر',
  );
  String get errNeedDays => _p(
    'Pick at least one day',
    'कम से कम एक दिन चुनें',
    'کم از کم ایک دن چنیں',
  );
  String get errNeedDate => _p('Pick the date', 'तारीख चुनें', 'تاریخ چنیں');
  String get errNeedDeparture =>
      _p('Pick the departure time', 'निकलने का समय चुनें', 'نکلنے کا وقت چنیں');
  String get errNeedWindow =>
      _p('Pick both times', 'दोनों समय चुनें', 'دونوں وقت چنیں');
  String get errSamePlace => _p(
    'Start and last place must be different',
    'शुरू और आखिरी जगह अलग होनी चाहिए',
    'شروع اور آخر کی جگہ الگ ہونی چاہیے',
  );
  String get errInvalidFare => _p(
    'Enter a number up to 20000',
    '20000 तक की संख्या डालें',
    '20000 تک کا ہندسہ ڈالیں',
  );
  String get stateLabel => _p('State', 'राज्य', 'ریاست');
  String get districtLabel => _p('District', 'ज़िला', 'ضلع');
  String get stateNameLabel => _p('State name', 'राज्य का नाम', 'ریاست کا نام');
  String get districtNameLabel =>
      _p('District name', 'ज़िले का नाम', 'ضلع کا نام');
  String get otherOption =>
      _p('Other (type it)', 'अन्य (लिखें)', 'کوئی اور (لکھیں)');
  String get chooseDistrict => _p('Choose district', 'ज़िला चुनें', 'ضلع چنیں');
  String districtOfPlace(String place) => _p(
    'Which district is $place in?',
    '$place किस ज़िले में है?',
    '$place کس ضلع میں ہے؟',
  );
  String districtButton(String label) =>
      _p('District: $label', 'ज़िला: $label', 'ضلع: $label');
  String get homeArea => _p(
    'Your state and district',
    'आपका राज्य और ज़िला',
    'آپ کی ریاست اور ضلع',
  );
  String get addAreaBanner => _p(
    'Add your state and district to your profile.',
    'अपनी प्रोफ़ाइल में राज्य और ज़िला जोड़ें।',
    'اپنی پروفائل میں ریاست اور ضلع جوڑیں۔',
  );
  String get addNow => _p('Add now', 'अभी जोड़ें', 'ابھی جوڑیں');
  String get hasVehicles =>
      _p('vehicles posted', 'गाड़ियाँ डाली गई हैं', 'گاڑیاں ڈالی گئی ہیں');
  String get todayStatus =>
      _p('Today’s status', 'आज की स्थिति', 'آج کی صورتِ حال');
  String get updateStatus => _p(
    'Update today’s status',
    'आज की स्थिति बताएँ',
    'آج کی صورتِ حال بتائیں',
  );
  String get statusOnTime => _p('On time', 'समय पर', 'وقت پر');
  String get statusDelayed => _p('Late', 'लेट', 'لیٹ');
  String get statusCancelled => _p('Cancelled today', 'आज रद्द', 'آج منسوخ');
  String get statusRescheduled => _p('New time', 'नया समय', 'نیا وقت');
  String get statusDiverted =>
      _p('Different route', 'दूसरे रास्ते से', 'دوسرے راستے سے');
  String get howLate => _p('How late?', 'कितना लेट?', 'کتنی لیٹ؟');
  String minutes(int n) => _p('$n min', '$n मिनट', '$n منٹ');
  String lateBy(int n) => _p('Late by $n min', '$n मिनट लेट', '$n منٹ لیٹ');
  String rescheduledTo(String t) =>
      _p('Leaves at $t instead', 'अब $t बजे निकलेगी', 'اب $t بجے نکلے گی');
  String get pickNewTime =>
      _p('Pick new time', 'नया समय चुनें', 'نیا وقت چنیں');
  String get errNeedNewTime =>
      _p('Pick the new time', 'नया समय चुनें', 'نیا وقت چنیں');
  String get routeNoteHint => _p(
    'Which way? e.g. via Riga',
    'किस रास्ते से? जैसे रीगा होकर',
    'کس راستے سے؟ جیسے ریگا ہو کر',
  );
  String get noteForTravellers => _p(
    'Note for travellers (optional)',
    'यात्रियों के लिए नोट (वैकल्पिक)',
    'مسافروں کے لیے نوٹ (اختیاری)',
  );
  String updatedAtTime(String t) =>
      _p('updated $t', '$t पर अपडेट', '$t پر اپ ڈیٹ');
  String get statusSaved =>
      _p('Status updated', 'स्थिति अपडेट हो गई', 'صورتِ حال اپ ڈیٹ ہو گئی');
  String get noStatusToday => _p(
    'No update from the driver today',
    'आज ड्राइवर से कोई अपडेट नहीं',
    'آج ڈرائیور کی طرف سے کوئی خبر نہیں',
  );
  String get savedOffline => _p(
    'Saved on the phone — will upload when back online',
    'फ़ोन पर सेव हुआ — इंटरनेट आने पर भेज दिया जाएगा',
    'فون میں محفوظ ہو گیا۔ انٹرنیٹ آنے پر بھیج دیا جائے گا',
  );
  String get signInToContinue => _p(
    'Sign in to continue',
    'आगे बढ़ने के लिए साइन-इन करें',
    'آگے بڑھنے کے لیے سائن اِن کریں',
  );
  String get signInWhy => _p(
    'Adding a route, confirming a timing and reporting need a Google sign-in, so one person can’t send many fake reports. Searching never needs it.',
    'रूट जोड़ने, समय की पुष्टि और रिपोर्ट के लिए Google साइन-इन ज़रूरी है, ताकि कोई एक व्यक्ति कई झूठी रिपोर्ट न भेज सके। खोजने के लिए इसकी ज़रूरत नहीं है।',
    'روٹ جوڑنے، وقت کی تصدیق اور رپورٹ کے لیے Google سائن اِن ضروری ہے، تاکہ ایک شخص کئی جھوٹی رپورٹیں نہ بھیج سکے۔ تلاش کے لیے اس کی ضرورت نہیں۔',
  );
  String get travellersToday =>
      _p('Travellers today', 'आज के यात्री', 'آج کے مسافر');
  String get reportWaiting =>
      _p('I’m waiting', 'इंतज़ार में हूँ', 'انتظار میں ہوں');
  String get reportCame => _p('It came', 'गाड़ी आ गई', 'گاڑی آ گئی');
  String get reportNotCame =>
      _p('It didn’t come', 'गाड़ी नहीं आई', 'گاڑی نہیں آئی');
  String get reportTitle =>
      _p('What’s happening?', 'क्या हाल है?', 'کیا حال ہے؟');
  String get whereAreYou =>
      _p('Where are you?', 'आप कहाँ हैं?', 'آپ کہاں ہیں؟');
  String get reportButton => _p('Report', 'रिपोर्ट करें', 'رپورٹ کریں');
  String get changeMyReport =>
      _p('Change my report', 'मेरी रिपोर्ट बदलें', 'میری رپورٹ بدلیں');
  String get removeMyReport =>
      _p('Remove my report', 'मेरी रिपोर्ट हटाएँ', 'میری رپورٹ ہٹائیں');
  String get reportSaved =>
      _p('Report sent', 'रिपोर्ट भेज दी', 'رپورٹ بھیج دی');
  String get removed => _p('Removed', 'हटा दिया', 'ہٹا دیا');
  String yourReport(String what) =>
      _p('Your report: $what', 'आपकी रिपोर्ट: $what', 'آپ کی رپورٹ: $what');
  String get noReportsYet => _p(
    'No reports from travellers yet today.',
    'आज अभी तक यात्रियों की कोई रिपोर्ट नहीं।',
    'آج ابھی تک مسافروں کی کوئی رپورٹ نہیں۔',
  );
  String groupWaiting(int n, String place) => _p(
    '$n waiting at $place',
    '$place पर $n लोग इंतज़ार में',
    '$place پر $n لوگ انتظار میں',
  );
  String groupCame(int n, String place) => _p(
    '$n say it came at $place',
    '$place पर $n ने कहा गाड़ी आ गई',
    '$place پر $n نے کہا گاڑی آ گئی',
  );
  String groupNotCame(int n, String place) => _p(
    '$n say it didn’t come at $place',
    '$place पर $n ने कहा गाड़ी नहीं आई',
    '$place پر $n نے کہا گاڑی نہیں آئی',
  );
  String latestAt(String t) => _p('latest $t', 'आखिरी $t', 'آخری $t');
  String get joinButton => _p('I’ll join', 'साथ चलना है', 'ساتھ چلنا ہے');
  String get changeJoin => _p('Change', 'बदलें', 'بدلیں');
  String get joinTitle => _p(
    'I’ll take this trip today',
    'आज इस गाड़ी से चलना है',
    'آج اس گاڑی سے جانا ہے',
  );
  String get howManyPeople => _p('How many people?', 'कितने लोग?', 'کتنے لوگ؟');
  String get boardAt =>
      _p('Where will you board?', 'कहाँ से चढ़ेंगे?', 'کہاں سے چڑھیں گے؟');
  String get showGenderToDriver => _p(
    'Say how many women and men',
    'बताएँ कितनी महिलाएँ और पुरुष',
    'بتائیں کہ کتنی خواتین اور مرد ہیں',
  );
  String get showGenderHelp => _p(
    'Off: not saved at all. On: anyone who opens this route sees these numbers.',
    'बंद: सेव ही नहीं होता। चालू: यह रूट खोलने वाला हर व्यक्ति ये संख्या देख सकता है।',
    'بند: محفوظ ہی نہیں ہوتا۔ چالو: یہ روٹ کھولنے والا ہر شخص یہ گنتی دیکھ سکتا ہے۔',
  );
  String get women => _p('Women', 'महिलाएँ', 'خواتین');
  String get men => _p('Men', 'पुरुष', 'مرد');
  String errGenderSum(int n) => _p(
    'Women + men must add up to $n',
    'महिलाएँ + पुरुष मिलाकर $n होने चाहिए',
    'خواتین اور مرد ملا کر $n ہونے چاہییں',
  );
  String get joinSaved => _p('Saved', 'सेव हो गया', 'محفوظ ہو گیا');
  String get cancelJoin => _p('I won’t go', 'नहीं जाना', 'نہیں جانا');
  String get noJoinsYet => _p(
    'Nobody has said they’ll join yet.',
    'अभी किसी ने साथ चलने को नहीं कहा।',
    'ابھی کسی نے ساتھ چلنے کو نہیں کہا۔',
  );
  String joiningCount(int n) => _p(
    '$n people plan to board today',
    'आज $n लोग चढ़ने वाले हैं',
    'آج $n لوگ چڑھنے والے ہیں',
  );
  String sharedGender(int groups, int male, int female) => _p(
    '$groups group(s) shared: $female women, $male men',
    '$groups समूहों ने बताया: $female महिलाएँ, $male पुरुष',
    '$groups گروپوں نے بتایا: $female خواتین، $male مرد',
  );
  String youAreJoining(int n, String place) => _p(
    'You: $n people from $place',
    'आप: $place से $n लोग',
    'آپ: $place سے $n لوگ',
  );
  String get faresPaid => _p(
    'Fares travellers paid',
    'यात्रियों ने कितना किराया दिया',
    'مسافروں نے کتنا کرایہ دیا',
  );
  String get noFaresYet => _p(
    'No fares reported yet.',
    'अभी कोई किराया नहीं बताया गया।',
    'ابھی کوئی کرایہ نہیں بتایا گیا۔',
  );
  String get reportFare => _p(
    'Report the fare I paid',
    'मैंने दिया किराया बताएँ',
    'میں نے جو کرایہ دیا وہ بتائیں',
  );
  String get changeMyFare =>
      _p('Change my fare', 'मेरा किराया बदलें', 'میرا کرایہ بدلیں');
  String get amountPaid =>
      _p('Amount paid', 'दिया गया किराया', 'دیا گیا کرایہ');
  String get fareSaved => _p(
    'Fare saved. Thank you!',
    'किराया सेव हो गया। धन्यवाद!',
    'کرایہ محفوظ ہو گیا۔ شکریہ!',
  );
  String fareSingle(int amount, int n) => _p(
    '₹$amount ($n report${n == 1 ? '' : 's'})',
    '₹$amount ($n रिपोर्ट)',
    '₹$amount ($n رپورٹ)',
  );
  String fareRange(int min, int max, int median, int n) => _p(
    '₹$min–₹$max, usually ₹$median ($n reports)',
    '₹$min–₹$max, आमतौर पर ₹$median ($n रिपोर्ट)',
    '₹$min–₹$max، عام طور پر ₹$median ($n رپورٹ)',
  );
  String get privacyPolicy =>
      _p('Privacy Policy', 'निजता नीति', 'رازداری کی پالیسی');
  String get termsAndConditions =>
      _p('Terms and Conditions', 'नियम एवं शर्तें', 'شرائط و ضوابط');
  String get legalAndPrivacy =>
      _p('Terms and privacy', 'शर्तें और निजता', 'شرائط اور رازداری');
  String get beforeYouStart =>
      _p('Before you start', 'शुरू करने से पहले', 'شروع کرنے سے پہلے');
  String get acceptCheckbox => _p(
    'I have read and I accept the Terms and Conditions and the Privacy Policy.',
    'मैंने नियम एवं शर्तें और निजता नीति पढ़ लीं और मैं इन्हें स्वीकार करता/करती हूँ।',
    'میں نے شرائط و ضوابط اور رازداری کی پالیسی پڑھ لی ہے اور میں انھیں قبول کرتا/کرتی ہوں۔',
  );
  String get readTerms => _p('Read the Terms', 'शर्तें पढ़ें', 'شرائط پڑھیں');
  String get readPrivacy => _p(
    'Read the Privacy Policy',
    'निजता नीति पढ़ें',
    'رازداری کی پالیسی پڑھیں',
  );
  String get continueButton => _p('Continue', 'आगे बढ़ें', 'آگے بڑھیں');
  String get mustAccept => _p(
    'Please tick the box to continue.',
    'आगे बढ़ने के लिए कृपया बॉक्स पर टिक करें।',
    'آگے بڑھنے کے لیے باکس پر ٹِک کریں۔',
  );
  String get updatedDocsTitle => _p(
    'We have updated our Terms and Privacy Policy',
    'हमने अपनी शर्तें और निजता नीति अपडेट की हैं',
    'ہم نے اپنی شرائط اور رازداری کی پالیسی اپ ڈیٹ کی ہے',
  );
  String get legalLoadFailed => _p(
    'Could not open the document.',
    'दस्तावेज़ नहीं खुल सका।',
    'دستاویز نہیں کھل سکی۔',
  );
  String get grievanceContact => _p(
    'Questions or complaints: ibtidaatech@gmail.com',
    'प्रश्न या शिकायत: ibtidaatech@gmail.com',
    'سوال یا شکایت: ibtidaatech@gmail.com',
  );
  String get deleteAccount =>
      _p('Delete my account', 'मेरा अकाउंट मिटाएँ', 'میرا اکاؤنٹ مٹائیں');
  String get deleteAccountTitle => _p(
    'Delete your account for ever?',
    'क्या अकाउंट हमेशा के लिए मिटाना है?',
    'کیا اکاؤنٹ ہمیشہ کے لیے مٹانا ہے؟',
  );
  String get deleteAccountBody => _p(
    'This removes every route you added, your confirmations, corrections, reports, joining plans and fares, and your driver profile if you have one. It cannot be undone.',
    'इससे आपके जोड़े सारे रूट, आपकी पुष्टियाँ, सुधार, रिपोर्ट, "साथ चलना है" और किराये, और ड्राइवर प्रोफ़ाइल (अगर है) मिट जाएँगे। यह वापस नहीं हो सकता।',
    'اس سے آپ کے جوڑے ہوئے سارے روٹ، آپ کی تصدیقیں، تصحیح، رپورٹیں، "ساتھ چلنا ہے" اور کرائے، اور ڈرائیور پروفائل (اگر ہے) مٹ جائیں گے۔ یہ واپس نہیں ہو سکتا۔',
  );
  String get deleteAccountKeep => _p(
    'A record that you accepted our Terms may be kept, and backups clear on their own cycle. The Privacy Policy explains this.',
    'आपने शर्तें स्वीकार कीं, इसका रिकॉर्ड रखा जा सकता है, और बैकअप अपने चक्र से साफ़ होते हैं। निजता नीति में यह समझाया गया है।',
    'آپ نے شرائط قبول کیں، اس کا ریکارڈ رکھا جا سکتا ہے، اور بیک اپ اپنے وقت پر صاف ہوتے ہیں۔ رازداری کی پالیسی میں یہ سمجھایا گیا ہے۔',
  );
  String get deleteForever =>
      _p('Delete for ever', 'हमेशा के लिए मिटाएँ', 'ہمیشہ کے لیے مٹائیں');
  String get deleting => _p(
    'Deleting your data…',
    'आपकी जानकारी मिटाई जा रही है…',
    'آپ کی معلومات مٹائی جا رہی ہے…',
  );
  String get deleteDone => _p(
    'Your account has been deleted.',
    'आपका अकाउंट मिट गया है।',
    'آپ کا اکاؤنٹ مٹ گیا ہے۔',
  );
  String get deleteNeedsInternet => _p(
    'Deleting an account needs an internet connection. Please try again when you are online.',
    'अकाउंट मिटाने के लिए इंटरनेट ज़रूरी है। ऑनलाइन होने पर फिर कोशिश करें।',
    'اکاؤنٹ مٹانے کے لیے انٹرنیٹ ضروری ہے۔ آن لائن ہونے پر پھر کوشش کریں۔',
  );
  String get addRoute => _p(
    'Add a route you know',
    'अपनी जानकारी का रूट जोड़ें',
    'جو روٹ آپ جانتے ہیں وہ جوڑیں',
  );
  String get addRouteTitle => _p('Add a route', 'रूट जोड़ें', 'روٹ جوڑیں');
  String get addRouteIntro => _p(
    'Know a vehicle on this route? Add what you know, so other travellers can see it. Add only what you are sure about.',
    'इस रूट पर कोई गाड़ी चलती है? जो आप जानते हैं वह जोड़ें, ताकि दूसरे यात्री देख सकें। सिर्फ़ वही जोड़ें जिसके बारे में आप पक्के हों।',
    'اس روٹ پر کوئی گاڑی چلتی ہے؟ جو آپ جانتے ہیں وہ جوڑیں تاکہ دوسرے مسافر دیکھ سکیں۔ صرف وہی جوڑیں جس کا آپ کو یقین ہو۔',
  );
  String get addRouteHonesty => _p(
    'Do not guess. A wrong timing can leave somebody waiting at a stop for nothing.',
    'अंदाज़े से न डालें। गलत समय से कोई व्यक्ति स्टॉप पर बेकार इंतज़ार कर सकता है।',
    'اندازے سے نہ ڈالیں۔ غلط وقت سے کوئی اسٹاپ پر بے کار انتظار کر سکتا ہے۔',
  );
  String get vehicleKind =>
      _p('What kind of vehicle?', 'कौन सी गाड़ी?', 'کون سی گاڑی؟');
  String get operatorName => _p(
    'Bus service or owner name',
    'बस सेवा या मालिक का नाम',
    'بس سروس یا مالک کا نام',
  );
  String get operatorHint =>
      _p('e.g. Sharma Bus Service', 'जैसे शर्मा बस सेवा', 'جیسے شرما بس سروس');
  String get unverified => _p('Unverified', 'असत्यापित', 'غیر مصدقہ');
  String get addedByTraveller => _p(
    'Added by a traveller',
    'एक यात्री द्वारा जोड़ा गया',
    'ایک مسافر نے جوڑا',
  );
  String get addedByUs => _p(
    'Added by Ibtidaa Tech',
    'Ibtidaa Tech द्वारा जोड़ा गया',
    'Ibtidaa Tech نے جوڑا',
  );
  String get unverifiedExplain => _p(
    'Added by a person, not by the operator. Check the reliability below before you rely on it.',
    'इसे किसी व्यक्ति ने जोड़ा है, गाड़ी चलाने वाले ने नहीं। भरोसा करने से पहले नीचे भरोसे का स्तर देखें।',
    'اسے کسی شخص نے جوڑا ہے، گاڑی چلانے والے نے نہیں۔ بھروسہ کرنے سے پہلے نیچے بھروسے کی سطح دیکھیں۔',
  );
  String get routeAdded => _p(
    'Route added. Thank you!',
    'रूट जुड़ गया। धन्यवाद!',
    'روٹ جڑ گیا۔ شکریہ!',
  );
  String get deleteRoute =>
      _p('Delete this route', 'यह रूट हटाएँ', 'یہ روٹ ہٹائیں');
  String get deleteRouteConfirm => _p(
    'Remove this route from the app? Anyone searching will stop seeing it.',
    'इस रूट को ऐप से हटाएँ? खोजने वालों को यह अब नहीं दिखेगा।',
    'اس روٹ کو ایپ سے ہٹائیں؟ تلاش کرنے والوں کو یہ پھر نہیں دکھے گا۔',
  );
  String get routeDeleted =>
      _p('Route removed', 'रूट हटा दिया गया', 'روٹ ہٹا دیا گیا');
  String get youAddedThis => _p(
    'You added this route',
    'यह रूट आपने जोड़ा था',
    'یہ روٹ آپ نے جوڑا تھا',
  );
  String get noResultsAddPrompt => _p(
    'If you know a vehicle on this route, you can add it for others.',
    'अगर आप इस रूट की कोई गाड़ी जानते हैं, तो दूसरों के लिए जोड़ सकते हैं।',
    'اگر آپ اس روٹ کی کوئی گاڑی جانتے ہیں تو دوسروں کے لیے جوڑ سکتے ہیں۔',
  );
  String get about => _p('About', 'ऐप के बारे में', 'ایپ کے بارے میں');
  String appVersion(String v) => _p('Version $v', 'संस्करण $v', 'ورژن $v');
  String get madeBy =>
      _p('An Ibtidaa Tech app', 'एक Ibtidaa Tech ऐप', 'Ibtidaa Tech کی ایپ');
  String get reportProblem =>
      _p('Report a problem', 'शिकायत करें', 'شکایت کریں');
  String get reportProblemTitle => _p(
    'Report this listing',
    'इस लिस्टिंग की शिकायत करें',
    'اس اندراج کی شکایت کریں',
  );
  String get reportProblemIntro => _p(
    'Tell us what is wrong with this listing. Your name is never shown to anyone.',
    'बताएँ कि इस लिस्टिंग में क्या गलत है। आपका नाम किसी को नहीं दिखाया जाता।',
    'بتائیں کہ اس اندراج میں کیا غلط ہے۔ آپ کا نام کسی کو نہیں دکھایا جاتا۔',
  );
  String get reportReasonLabel =>
      _p('What is wrong?', 'क्या गलत है?', 'کیا غلط ہے؟');
  String get reportDetails => _p(
    'Anything else we should know',
    'और कुछ बताना चाहें',
    'اور کچھ بتانا چاہیں',
  );
  String get reportDetailsHint => _p(
    'e.g. it stopped running last month',
    'जैसे पिछले महीने से बंद है',
    'جیسے پچھلے مہینے سے بند ہے',
  );
  String get reportSend => _p('Send report', 'शिकायत भेजें', 'شکایت بھیجیں');
  String get errNeedReason =>
      _p('Choose what is wrong', 'चुनें कि क्या गलत है', 'چنیں کہ کیا غلط ہے');
  String get reportSent => _p(
    'Thank you. We have your report.',
    'धन्यवाद। आपकी शिकायत मिल गई।',
    'شکریہ۔ آپ کی شکایت مل گئی۔',
  );
  String get reportAlreadySent => _p(
    'You reported this listing',
    'आपने इसकी शिकायत कर दी है',
    'آپ اس کی شکایت کر چکے ہیں',
  );
  String get reportPromise => _p(
    'We reply within 24 hours and try to settle it within 15 days. Anything showing a person\'s private information is taken down first.',
    'हम 24 घंटे में जवाब देते हैं और 15 दिन में निपटाने की कोशिश करते हैं। किसी की निजी जानकारी दिखाने वाली बात सबसे पहले हटाई जाती है।',
    'ہم 24 گھنٹے میں جواب دیتے ہیں اور 15 دن میں نمٹانے کی کوشش کرتے ہیں۔ کسی کی ذاتی معلومات دکھانے والی بات سب سے پہلے ہٹائی جاتی ہے۔',
  );
  String get reportEmergency => _p(
    'If somebody is in danger, call the police on 112. This app cannot help in an emergency.',
    'अगर किसी को खतरा है तो 112 पर पुलिस को कॉल करें। आपात स्थिति में यह ऐप मदद नहीं कर सकता।',
    'اگر کسی کو خطرہ ہو تو 112 پر پولیس کو کال کریں۔ ہنگامی حالت میں یہ ایپ مدد نہیں کر سکتی۔',
  );
  String get reasonWrongTiming =>
      _p('The timing is wrong', 'समय गलत है', 'وقت غلط ہے');
  String get reasonNotRunning => _p(
    'This vehicle does not run any more',
    'यह गाड़ी अब नहीं चलती',
    'یہ گاڑی اب نہیں چلتی',
  );
  String get reasonDoesNotExist => _p(
    'There is no such vehicle or route',
    'ऐसी कोई गाड़ी या रूट नहीं है',
    'ایسی کوئی گاڑی یا روٹ نہیں ہے',
  );
  String get reasonWrongFare =>
      _p('The fare is wrong', 'किराया गलत है', 'کرایہ غلط ہے');
  String get reasonUnsafe => _p(
    'Unsafe or rude behaviour by the driver',
    'चालक का व्यवहार असुरक्षित या अभद्र',
    'ڈرائیور کا رویہ غیر محفوظ یا بدتمیز',
  );
  String get reasonPersonalInfo => _p(
    'It shows somebody\'s personal information',
    'इसमें किसी की निजी जानकारी दिख रही है',
    'اس میں کسی کی ذاتی معلومات دکھ رہی ہے',
  );
  String get reasonSpam =>
      _p('Spam or advertising', 'स्पैम या विज्ञापन', 'اسپیم یا اشتہار');
  String get reasonDuplicate => _p(
    'The same vehicle is listed twice',
    'एक ही गाड़ी दो बार दी हुई है',
    'ایک ہی گاڑی دو بار دی ہوئی ہے',
  );
  String get reasonOther => _p('Something else', 'कुछ और', 'کچھ اور');
  String get admin => _p('Admin', 'प्रशासन', 'ایڈمن');
  String get adminQueue =>
      _p('Reports to look at', 'देखने वाली शिकायतें', 'دیکھنے والی شکایتیں');
  String get adminNoReports => _p(
    'Nothing waiting. Every report has been dealt with.',
    'कुछ बाकी नहीं। सारी शिकायतें निपट गई हैं।',
    'کچھ باقی نہیں۔ ساری شکایتیں نمٹ گئی ہیں۔',
  );
  String get adminNotAllowed => _p(
    'This account is not an administrator.',
    'यह अकाउंट प्रशासक नहीं है।',
    'یہ اکاؤنٹ ایڈمن نہیں ہے۔',
  );
  String get adminOpenListing =>
      _p('Open listing', 'लिस्टिंग खोलें', 'اندراج کھولیں');
  String get adminHideListing =>
      _p('Hide listing', 'लिस्टिंग छिपाएँ', 'اندراج چھپائیں');
  String get adminShowListing =>
      _p('Show it again', 'फिर दिखाएँ', 'پھر دکھائیں');
  String get adminDeleteListing =>
      _p('Delete listing', 'लिस्टिंग मिटाएँ', 'اندراج مٹائیں');
  String get adminBlockDriver =>
      _p('Block the account', 'अकाउंट बंद करें', 'اکاؤنٹ بند کریں');
  String get adminUnblockDriver =>
      _p('Unblock the account', 'अकाउंट खोलें', 'اکاؤنٹ کھولیں');
  String get adminMarkDone =>
      _p('Mark as done', 'निपटा हुआ चिह्नित करें', 'نمٹ گیا');
  String get adminListingHidden =>
      _p('Listing hidden', 'लिस्टिंग छिप गई', 'اندراج چھپ گیا');
  String get adminListingShown => _p(
    'Listing is visible again',
    'लिस्टिंग फिर दिख रही है',
    'اندراج پھر دکھ رہا ہے',
  );
  String get adminListingDeleted =>
      _p('Listing deleted', 'लिस्टिंग मिट गई', 'اندراج مٹ گیا');
  String get adminListingGone => _p(
    'That listing has already been deleted.',
    'वह लिस्टिंग पहले ही मिट चुकी है।',
    'وہ اندراج پہلے ہی مٹ چکا ہے۔',
  );
  String get adminMarkedDone =>
      _p('Marked as done', 'निपटा हुआ चिह्नित', 'نمٹا ہوا نشان لگا دیا');
  String adminBlocked(int hidden) => _p(
    'Account blocked. $hidden listing(s) hidden.',
    'अकाउंट बंद। $hidden लिस्टिंग छिपा दी गईं।',
    'اکاؤنٹ بند۔ $hidden اندراج چھپا دیے گئے۔',
  );
  String get adminUnblocked => _p(
    'Account unblocked. Their old listings stay hidden until they resume each one.',
    'अकाउंट खुल गया। उनकी पुरानी लिस्टिंग तब तक छिपी रहेंगी जब तक वे खुद हर एक चालू न करें।',
    'اکاؤنٹ کھل گیا۔ پرانے اندراج تب تک چھپے رہیں گے جب تک وہ خود ہر ایک چالو نہ کریں۔',
  );
  String get adminDeleteConfirm => _p(
    'Delete this listing for everybody? This cannot be undone. Hiding it is usually enough.',
    'यह लिस्टिंग सबके लिए मिटाएँ? यह वापस नहीं हो सकता। आमतौर पर छिपाना ही काफ़ी है।',
    'یہ اندراج سب کے لیے مٹائیں؟ یہ واپس نہیں ہو سکتا۔ عام طور پر چھپانا ہی کافی ہے۔',
  );
  String get adminBlockConfirm => _p(
    'Block this account and hide every listing it posted? They will not be able to post or update anything.',
    'यह अकाउंट बंद करें और उसकी सारी लिस्टिंग छिपाएँ? वे कुछ भी डाल या बदल नहीं पाएँगे।',
    'یہ اکاؤنٹ بند کریں اور اس کے سارے اندراج چھپائیں؟ وہ کچھ بھی ڈال یا بدل نہیں سکیں گے۔',
  );
  String get adminReportedBy =>
      _p('Reported by', 'शिकायत करने वाला', 'شکایت کرنے والا');
  String get adminDriverPosted =>
      _p('Driver\'s own', 'चालक की अपनी', 'ڈرائیور کا اپنا');
  String get claimRoute =>
      _p('This is my vehicle', 'यह गाड़ी मेरी है', 'یہ گاڑی میری ہے');
  String get claimRouteExplain => _p(
    'Post this route as your own, with your vehicle and your timings. Check every detail before saving — it is somebody else\'s guess until you correct it. The old unverified listing is hidden once yours is saved.',
    'इस रूट को अपनी गाड़ी और अपने समय के साथ खुद डालें। सेव करने से पहले हर बात जाँच लें — जब तक आप सुधार न करें यह किसी और का अंदाज़ा है। आपका सेव होने पर पुरानी असत्यापित लिस्टिंग छिप जाएगी।',
    'اس روٹ کو اپنی گاڑی اور اپنے وقت کے ساتھ خود ڈالیں۔ محفوظ کرنے سے پہلے ہر بات جانچ لیں۔ آپ کا روٹ محفوظ ہونے پر پرانا غیر مصدقہ اندراج چھپ جائے گا۔',
  );
  String get claimRouteTitle => _p(
    'Post this route as yours',
    'इस रूट को अपना बनाकर डालें',
    'اس روٹ کو اپنا بنا کر ڈالیں',
  );
  String get claimDone => _p(
    'Posted. The unverified listing is hidden.',
    'डाल दिया गया। असत्यापित लिस्टिंग छिप गई।',
    'ڈال دیا گیا۔ غیر مصدقہ اندراج چھپ گیا۔',
  );
  String get designedBy => _p(
    'Designed and developed by Ibtidaa Tech',
    'Ibtidaa Tech द्वारा डिज़ाइन और विकसित',
    'ڈیزائن اور تیاری: Ibtidaa Tech',
  );
  String get change => _p('Change', 'बदलें', 'بدلیں');
  String get mode =>
      _p('Open the app as', 'ऐप इस रूप में खोलें', 'ایپ اس طرح کھولیں');
  String get modePassenger => _p('Passenger', 'यात्री', 'مسافر');
  String get modeDriver => _p('Driver', 'चालक', 'ڈرائیور');
  String get modeWhy => _p(
    'Only decides which screen opens first. Both are always one tap away — a driver travels as a passenger too.',
    'यह सिर्फ़ तय करता है कि पहले कौन सी स्क्रीन खुले। दोनों हमेशा एक टैप दूर हैं — चालक भी यात्री बनकर सफ़र करता है।',
    'اس سے صرف یہ طے ہوتا ہے کہ پہلے کون سی اسکرین کھلے۔',
  );
  String get claimOldStays => _p(
    'Your trip is posted, but the old listing could not be hidden. Please report it so we remove it.',
    'आपकी यात्रा डल गई, लेकिन पुरानी लिस्टिंग छिप नहीं सकी। कृपया उसकी शिकायत करें ताकि हम हटा दें।',
    'آپ کا روٹ ڈل گیا، لیکن پرانا اندراج چھپ نہیں سکا۔ براہِ کرم اس کی شکایت کریں تاکہ ہم ہٹا دیں۔',
  );
}
