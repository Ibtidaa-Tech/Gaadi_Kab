import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

/// App languages. Round 1: Hindi and English.
enum AppLang { en, hi }

/// Holds the current language for the whole app.
/// Starts from the phone's language; the toggle in the app bar changes it
/// for this session (not remembered after restart yet).
final ValueNotifier<AppLang> appLang = ValueNotifier<AppLang>(
  PlatformDispatcher.instance.locale.languageCode == 'hi'
      ? AppLang.hi
      : AppLang.en,
);

/// Put above MaterialApp so every screen that calls [S.of] rebuilds when the
/// language changes.
class LangScope extends InheritedNotifier<ValueNotifier<AppLang>> {
  const LangScope({
    super.key,
    required ValueNotifier<AppLang> super.notifier,
    required super.child,
  });
}

/// All user-facing text. Each getter returns English or Hindi.
/// Getters (not string keys) so a typo is a compile error, not a blank label.
class S {
  const S(this.lang);

  final AppLang lang;

  static S of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LangScope>();
    return S(scope?.notifier?.value ?? appLang.value);
  }

  bool get isHindi => lang == AppLang.hi;

  String _p(String en, String hi) => lang == AppLang.hi ? hi : en;

  // General
  String get appName => _p('Gaadi Kab?', 'गाड़ी कब?');
  String get switchLanguage => _p('हिंदी', 'English');
  String get retry => _p('Try again', 'फिर से कोशिश करें');
  String get save => _p('Save', 'सेव करें');
  String get cancel => _p('Cancel', 'रद्द करें');
  String get edit => _p('Edit', 'बदलें');
  String get fieldRequired => _p('Required', 'ज़रूरी है');
  String get optional => _p('optional', 'वैकल्पिक');
  String get somethingWentWrong =>
      _p('Something went wrong.', 'कुछ गड़बड़ हो गई।');
  String get noPermission => _p(
    'Not allowed. Check your driver profile is active.',
    'अनुमति नहीं है। देखें कि आपकी ड्राइवर प्रोफ़ाइल चालू है।',
  );
  String get searchIndexMissing => _p(
    'Search index is not set up yet (developer: deploy firestore.indexes.json).',
    'सर्च इंडेक्स अभी सेट नहीं है (डेवलपर: firestore.indexes.json डिप्लॉय करें)।',
  );

  // Search
  String get from => _p('From', 'कहाँ से');
  String get to => _p('To', 'कहाँ तक');
  String get placeHint => _p('Town or village, e.g. Pupri', 'शहर या गाँव, जैसे पुपरी');
  String get search => _p('Find vehicles', 'गाड़ी खोजें');
  String get swap => _p('Swap', 'उल्टा करें');
  String get searchIntro => _p(
    'See buses, jeeps, tempos and e-rickshaws that drivers have posted for your route.',
    'आपके रूट पर ड्राइवरों द्वारा डाली गई बस, जीप, टेम्पो और ई-रिक्शा देखें।',
  );
  String get noResults => _p(
    'No vehicles posted for this route yet.',
    'इस रूट पर अभी कोई गाड़ी नहीं डाली गई है।',
  );
  String get noResultsTip => _p(
    'Try just the town or village name (e.g. "Sitamarhi", not "Sitamarhi bus stand"), in the same script the driver used.',
    'सिर्फ़ शहर या गाँव का नाम लिखें (जैसे "सीतामढ़ी", न कि "सीतामढ़ी बस स्टैंड")।',
  );
  String resultsCount(int n) =>
      _p('$n vehicle${n == 1 ? '' : 's'} found', '$n गाड़ी मिली');

  // Trip display
  String get today => _p('Runs today', 'आज चलेगी');
  String get notToday => _p('Not today', 'आज नहीं');
  String get daily => _p('Every day', 'रोज़');
  String get leavesWhenFull => _p('Leaves when full', 'भरने पर निकलती है');
  String usuallyBetween(String a, String b) =>
      _p('usually $a – $b', 'आमतौर पर $a – $b के बीच');
  String departsAt(String place, String time) =>
      _p('Leaves $place at $time', '$place से $time बजे');
  String timeNotGivenAt(String place) =>
      _p('Time at $place not given', '$place का समय नहीं दिया गया');
  String fareFullRoute(int fare) =>
      _p('Fare (full route): ₹$fare', 'किराया (पूरा रूट): ₹$fare');
  String get fareNotGiven => _p('Fare not given', 'किराया नहीं दिया गया');
  String seats(int n) => _p('$n seats', '$n सीट');
  String get stops => _p('Stops', 'रुकने की जगहें');
  String get schedule => _p('Schedule', 'कब चलती है');
  String get vehicle => _p('Vehicle', 'गाड़ी');
  String get driver => _p('Driver', 'ड्राइवर');
  String get notes => _p('Notes', 'नोट');
  String get postedByDriver => _p('Posted by the driver', 'ड्राइवर द्वारा डाला गया');
  String get tripDetails => _p('Trip details', 'यात्रा की जानकारी');
  String get timingsMayChange => _p(
    'Timings and today’s status are posted by the driver and can change.',
    'समय और आज की स्थिति ड्राइवर ने डाली है और बदल सकती है।',
  );
  List<String> get weekdaysShort => isHindi
      ? const ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि']
      : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  String onDate(String date) => _p('On $date', '$date को');

  // Sign-in
  String get forDrivers => _p('For drivers', 'ड्राइवरों के लिए');
  String get signInTitle => _p('Driver sign-in', 'ड्राइवर साइन-इन');
  String get signInExplain => _p(
    'Sign in to post your route and timings. Travellers do not need to sign in.',
    'अपना रूट और समय डालने के लिए साइन-इन करें। यात्रियों को साइन-इन की ज़रूरत नहीं है।',
  );
  String get signInWithGoogle => _p('Sign in with Google', 'Google से साइन-इन करें');
  String get signOut => _p('Sign out', 'साइन-आउट');
  String get signInFailed => _p('Sign-in failed.', 'साइन-इन नहीं हो पाया।');

  // Driver profile
  String get driverProfile => _p('Driver profile', 'ड्राइवर प्रोफ़ाइल');
  String get registerAsDriver => _p('Register as a driver', 'ड्राइवर के रूप में रजिस्टर करें');
  String get yourName => _p('Your name', 'आपका नाम');
  String get mobileNumber => _p('Mobile number', 'मोबाइल नंबर');
  String get mobileHelp => _p(
    'Not shown to travellers.',
    'यात्रियों को नहीं दिखेगा।',
  );
  String get invalidMobile =>
      _p('Enter a 10-digit mobile number', '10 अंकों का मोबाइल नंबर डालें');
  String get vehicleType => _p('Vehicle type', 'गाड़ी का प्रकार');
  String get localName => _p('What people call it locally', 'स्थानीय नाम');
  String get localNameHint => _p('e.g. tempo, magic, toto', 'जैसे टेम्पो, मैजिक, टोटो');
  String get vehicleNumber => _p('Vehicle number', 'गाड़ी नंबर');
  String get vehicleNumberHint => _p('e.g. BR06PA1234', 'जैसे BR06PA1234');
  String get invalidVehicleNumber => _p(
    'Letters and numbers only, 6–12 characters',
    'सिर्फ़ अक्षर और अंक, 6–12 कैरेक्टर',
  );
  String get seatCount => _p('Passenger seats', 'सवारी सीटें');
  String get invalidSeats => _p('Enter 1–80', '1–80 डालें');
  String get permitConfirm => _p(
    'My vehicle has a commercial permit (yellow number plate) to carry passengers.',
    'मेरी गाड़ी के पास सवारी ढोने का कमर्शियल परमिट (पीली नंबर प्लेट) है।',
  );
  String get permitRequired => _p(
    'Only vehicles with a passenger permit can be listed.',
    'सिर्फ़ परमिट वाली गाड़ियाँ ही डाली जा सकती हैं।',
  );
  String get profileSaved => _p('Profile saved', 'प्रोफ़ाइल सेव हो गई');
  String get accountBlocked => _p(
    'Your driver account has been blocked. Contact Ibtidaa Tech.',
    'आपका ड्राइवर अकाउंट रोक दिया गया है। Ibtidaa Tech से संपर्क करें।',
  );

  // Driver trips
  String get myTrips => _p('My trips', 'मेरी यात्राएँ');
  String get noTripsYet => _p(
    'You have not posted any trips yet.',
    'आपने अभी कोई यात्रा नहीं डाली है।',
  );
  String get postTrip => _p('Post a trip', 'यात्रा डालें');
  String get editTrip => _p('Edit trip', 'यात्रा बदलें');
  String get tripSaved => _p('Trip saved', 'यात्रा सेव हो गई');
  String get active => _p('Active', 'चालू');
  String get paused => _p('Paused', 'बंद');
  String get pauseTrip => _p('Pause (hide from search)', 'बंद करें (सर्च से हटाएँ)');
  String get resumeTrip => _p('Resume', 'फिर चालू करें');

  // Trip form
  String get route => _p('Route', 'रूट');
  String get startPlace => _p('Starting place', 'शुरू की जगह');
  String get endPlace => _p('Last place', 'आखिरी जगह');
  String stopN(int n) => _p('Stop $n', 'स्टॉप $n');
  String get spot => _p('Exact spot', 'सही जगह');
  String get spotHint => _p('e.g. bus stand, station chowk', 'जैसे बस स्टैंड, स्टेशन चौक');
  String get addStop => _p('Add a stop in between', 'बीच में स्टॉप जोड़ें');
  String get removeStop => _p('Remove stop', 'स्टॉप हटाएँ');
  String get timeAtStop => _p('Time', 'समय');
  String get departureTime => _p('Departure time', 'निकलने का समय');
  String get pickTime => _p('Pick time', 'समय चुनें');
  String get howOften => _p('How often', 'कितनी बार');
  String get dailyRoute => _p('Regular route', 'रोज़ का रूट');
  String get oneTrip => _p('One trip', 'एक बार');
  String get whichDays => _p('Which days', 'किन दिनों');
  String get pickDate => _p('Pick date', 'तारीख चुनें');
  String get timing => _p('Timing', 'समय');
  String get fixedTime => _p('Fixed time', 'तय समय');
  String get whenFull => _p('When full', 'भरने पर');
  String get windowFrom => _p('Usually from', 'आमतौर पर से');
  String get windowTo => _p('Usually until', 'आमतौर पर तक');
  String get fare => _p('Fare, first to last place (₹)', 'किराया, शुरू से आखिर तक (₹)');
  String get notesHint => _p(
    'e.g. extra trips on market day',
    'जैसे हाट के दिन ज़्यादा चक्कर',
  );
  String get errNeedDays => _p('Pick at least one day', 'कम से कम एक दिन चुनें');
  String get errNeedDate => _p('Pick the date', 'तारीख चुनें');
  String get errNeedDeparture => _p('Pick the departure time', 'निकलने का समय चुनें');
  String get errNeedWindow => _p('Pick both times', 'दोनों समय चुनें');
  String get errSamePlace => _p(
    'Start and last place must be different',
    'शुरू और आखिरी जगह अलग होनी चाहिए',
  );
  String get errInvalidFare => _p('Enter a number up to 20000', '20000 तक की संख्या डालें');

  // State and district (round 2)
  String get stateLabel => _p('State', 'राज्य');
  String get districtLabel => _p('District', 'ज़िला');
  String get stateNameLabel => _p('State name', 'राज्य का नाम');
  String get districtNameLabel => _p('District name', 'ज़िले का नाम');
  String get otherOption => _p('Other (type it)', 'अन्य (लिखें)');
  String get chooseDistrict => _p('Choose district', 'ज़िला चुनें');
  String districtOfPlace(String place) =>
      _p('Which district is $place in?', '$place किस ज़िले में है?');
  String districtButton(String label) => _p('District: $label', 'ज़िला: $label');
  String get homeArea => _p('Your state and district', 'आपका राज्य और ज़िला');
  String get addAreaBanner => _p(
    'Add your state and district to your profile.',
    'अपनी प्रोफ़ाइल में राज्य और ज़िला जोड़ें।',
  );
  String get addNow => _p('Add now', 'अभी जोड़ें');
  String get hasVehicles => _p('vehicles posted', 'गाड़ियाँ डाली गई हैं');

  // Live status (round 2)
  String get todayStatus => _p('Today’s status', 'आज की स्थिति');
  String get updateStatus => _p('Update today’s status', 'आज की स्थिति बताएँ');
  String get statusOnTime => _p('On time', 'समय पर');
  String get statusDelayed => _p('Late', 'लेट');
  String get statusCancelled => _p('Cancelled today', 'आज रद्द');
  String get statusRescheduled => _p('New time', 'नया समय');
  String get statusDiverted => _p('Different route', 'दूसरे रास्ते से');
  String get howLate => _p('How late?', 'कितना लेट?');
  String minutes(int n) => _p('$n min', '$n मिनट');
  String lateBy(int n) => _p('Late by $n min', '$n मिनट लेट');
  String rescheduledTo(String t) =>
      _p('Leaves at $t instead', 'अब $t बजे निकलेगी');
  String get pickNewTime => _p('Pick new time', 'नया समय चुनें');
  String get errNeedNewTime => _p('Pick the new time', 'नया समय चुनें');
  String get routeNoteHint => _p(
    'Which way? e.g. via Riga',
    'किस रास्ते से? जैसे रीगा होकर',
  );
  String get noteForTravellers =>
      _p('Note for travellers (optional)', 'यात्रियों के लिए नोट (वैकल्पिक)');
  String updatedAtTime(String t) => _p('updated $t', '$t पर अपडेट');
  String get statusSaved => _p('Status updated', 'स्थिति अपडेट हो गई');
  String get noStatusToday => _p(
    'No update from the driver today',
    'आज ड्राइवर से कोई अपडेट नहीं',
  );

  // Round 3: saving without signal
  String get savedOffline => _p(
    'Saved on the phone — will upload when back online',
    'फ़ोन पर सेव हुआ — इंटरनेट आने पर भेज दिया जाएगा',
  );

  // Round 3: traveller sign-in
  String get signInToContinue =>
      _p('Sign in to continue', 'आगे बढ़ने के लिए साइन-इन करें');
  String get signInWhy => _p(
    'Reports, "I’ll join" and fares need a Google sign-in, so one person can’t send many fake reports. Searching never needs it.',
    'रिपोर्ट, "साथ चलना है" और किराया बताने के लिए Google साइन-इन ज़रूरी है, ताकि कोई एक व्यक्ति कई झूठी रिपोर्ट न भेज सके। खोजने के लिए इसकी ज़रूरत नहीं है।',
  );

  // Round 3: passenger reports
  String get travellersToday => _p('Travellers today', 'आज के यात्री');
  String get reportWaiting => _p('I’m waiting', 'इंतज़ार में हूँ');
  String get reportCame => _p('It came', 'गाड़ी आ गई');
  String get reportNotCame => _p('It didn’t come', 'गाड़ी नहीं आई');
  String get reportTitle => _p('What’s happening?', 'क्या हाल है?');
  String get whereAreYou => _p('Where are you?', 'आप कहाँ हैं?');
  String get reportButton => _p('Report', 'रिपोर्ट करें');
  String get changeMyReport => _p('Change my report', 'मेरी रिपोर्ट बदलें');
  String get removeMyReport => _p('Remove my report', 'मेरी रिपोर्ट हटाएँ');
  String get reportSaved => _p('Report sent', 'रिपोर्ट भेज दी');
  String get removed => _p('Removed', 'हटा दिया');
  String yourReport(String what) =>
      _p('Your report: $what', 'आपकी रिपोर्ट: $what');
  String get noReportsYet => _p(
    'No reports from travellers yet today.',
    'आज अभी तक यात्रियों की कोई रिपोर्ट नहीं।',
  );
  String groupWaiting(int n, String place) =>
      _p('$n waiting at $place', '$place पर $n लोग इंतज़ार में');
  String groupCame(int n, String place) =>
      _p('$n say it came at $place', '$place पर $n ने कहा गाड़ी आ गई');
  String groupNotCame(int n, String place) =>
      _p('$n say it didn’t come at $place', '$place पर $n ने कहा गाड़ी नहीं आई');
  String latestAt(String t) => _p('latest $t', 'आखिरी $t');

  // Round 3: "I'll join"
  String get joinButton => _p('I’ll join', 'साथ चलना है');
  String get changeJoin => _p('Change', 'बदलें');
  String get joinTitle =>
      _p('I’ll take this trip today', 'आज इस गाड़ी से चलना है');
  String get howManyPeople => _p('How many people?', 'कितने लोग?');
  String get boardAt => _p('Where will you board?', 'कहाँ से चढ़ेंगे?');
  String get showGenderToDriver => _p(
    'Show the driver how many women and men',
    'ड्राइवर को बताएँ कितनी महिलाएँ और पुरुष',
  );
  String get showGenderHelp => _p(
    'Off: not saved at all. On: anyone who opens this trip, including the driver, sees these numbers.',
    'बंद: सेव ही नहीं होता। चालू: यह यात्रा खोलने वाले सभी, ड्राइवर समेत, ये संख्या देख सकते हैं।',
  );
  String get women => _p('Women', 'महिलाएँ');
  String get men => _p('Men', 'पुरुष');
  String errGenderSum(int n) => _p(
    'Women + men must add up to $n',
    'महिलाएँ + पुरुष मिलाकर $n होने चाहिए',
  );
  String get joinSaved => _p(
    'Saved — the driver can see it',
    'सेव हो गया — ड्राइवर देख सकता है',
  );
  String get cancelJoin => _p('I won’t go', 'नहीं जाना');
  String get noJoinsYet => _p(
    'Nobody has said they’ll join yet.',
    'अभी किसी ने साथ चलने को नहीं कहा।',
  );
  String joiningCount(int n) =>
      _p('$n people plan to board today', 'आज $n लोग चढ़ने वाले हैं');
  String sharedGender(int groups, int male, int female) => _p(
    '$groups group(s) shared: $female women, $male men',
    '$groups समूहों ने बताया: $female महिलाएँ, $male पुरुष',
  );
  String youAreJoining(int n, String place) => _p(
    'You: $n people from $place',
    'आप: $place से $n लोग',
  );

  // Round 3: fares
  String get faresPaid => _p('Fares travellers paid', 'यात्रियों ने कितना किराया दिया');
  String get noFaresYet => _p('No fares reported yet.', 'अभी कोई किराया नहीं बताया गया।');
  String get reportFare => _p('Report the fare I paid', 'मैंने दिया किराया बताएँ');
  String get changeMyFare => _p('Change my fare', 'मेरा किराया बदलें');
  String get amountPaid => _p('Amount paid', 'दिया गया किराया');
  String get fareSaved => _p('Fare saved. Thank you!', 'किराया सेव हो गया। धन्यवाद!');
  String fareSingle(int amount, int n) => _p(
    '₹$amount ($n report${n == 1 ? '' : 's'})',
    '₹$amount ($n रिपोर्ट)',
  );
  String fareRange(int min, int max, int median, int n) => _p(
    '₹$min–₹$max, usually ₹$median ($n reports)',
    '₹$min–₹$max, आमतौर पर ₹$median ($n रिपोर्ट)',
  );

  // Round 4: legal documents and consent
  String get privacyPolicy => _p('Privacy Policy', 'निजता नीति');
  String get termsAndConditions => _p('Terms and Conditions', 'नियम एवं शर्तें');
  String get legalAndPrivacy => _p('Terms and privacy', 'शर्तें और निजता');
  String get welcomeTitle => _p('Welcome to Gaadi Kab?', 'गाड़ी कब? में आपका स्वागत है');
  String get welcomeTagline => _p(
    'Timings, delays and fares for local shared vehicles — posted by the drivers themselves.',
    'स्थानीय साझा सवारी के समय, देरी और किराया — चालकों द्वारा खुद डाले गए।',
  );
  String get beforeYouStart => _p('Before you start', 'शुरू करने से पहले');
  String get pointNoticeBoard => _p(
    'This app is a notice board. Drivers post their own timings and fares.',
    'यह ऐप एक सूचना पट्ट है। चालक अपना समय और किराया खुद डालते हैं।',
  );
  String get pointNotVerified => _p(
    'We do not check whether anything posted is true. A vehicle may be late, cancelled, or may not run at all.',
    'हम यह जाँच नहीं करते कि डाली गई बात सही है या नहीं। गाड़ी लेट हो सकती है, रद्द हो सकती है, या चल ही नहीं सकती।',
  );
  String get pointNotOperator => _p(
    'Ibtidaa Tech is not a transport company. We own no vehicles, book nothing and take no money.',
    'Ibtidaa Tech परिवहन कंपनी नहीं है। हमारी कोई गाड़ी नहीं, हम कोई बुकिंग नहीं करते और कोई पैसा नहीं लेते।',
  );
  String get pointConfirm => _p(
    'Always confirm with the driver before you set out. Do not rely on this app for a train, a flight, a hospital visit or an exam.',
    'निकलने से पहले हमेशा चालक से पुष्टि करें। ट्रेन, फ़्लाइट, अस्पताल या परीक्षा के लिए इस ऐप पर भरोसा न करें।',
  );
  String get pointSafety => _p(
    'Do not wait alone at an isolated place or at night because of a timing shown here.',
    'यहाँ दिखाए गए समय के भरोसे अकेले सुनसान जगह पर या रात में इंतज़ार न करें।',
  );
  String get pointPublic => _p(
    'Anything you post — trips, reports, fares — is public. Your mobile number is not.',
    'आप जो भी डालते हैं — यात्रा, रिपोर्ट, किराया — सार्वजनिक है। आपका मोबाइल नंबर नहीं।',
  );
  String get pointSearchFree => _p(
    'Searching needs no account. We ask you to sign in only when you want to post something.',
    'खोजने के लिए अकाउंट ज़रूरी नहीं। साइन-इन तभी माँगते हैं जब आप कुछ डालना चाहें।',
  );
  String get pointAge => _p(
    'You must be 18 or older to create an account and post.',
    'अकाउंट बनाने और कुछ डालने के लिए आपकी उम्र 18 वर्ष या अधिक होनी चाहिए।',
  );
  String get acceptCheckbox => _p(
    'I have read and I accept the Terms and Conditions and the Privacy Policy.',
    'मैंने नियम एवं शर्तें और निजता नीति पढ़ लीं और मैं इन्हें स्वीकार करता/करती हूँ।',
  );
  String get readTerms => _p('Read the Terms', 'शर्तें पढ़ें');
  String get readPrivacy => _p('Read the Privacy Policy', 'निजता नीति पढ़ें');
  String get continueButton => _p('Continue', 'आगे बढ़ें');
  String get mustAccept => _p(
    'Please tick the box to continue.',
    'आगे बढ़ने के लिए कृपया बॉक्स पर टिक करें।',
  );
  String get updatedDocsTitle => _p(
    'We have updated our Terms and Privacy Policy',
    'हमने अपनी शर्तें और निजता नीति अपडेट की हैं',
  );
  String get legalLoadFailed => _p(
    'Could not open the document.',
    'दस्तावेज़ नहीं खुल सका।',
  );
  String get grievanceContact => _p(
    'Questions or complaints: ibtidaatech@gmail.com',
    'प्रश्न या शिकायत: ibtidaatech@gmail.com',
  );

  // Round 4: account deletion
  String get deleteAccount => _p('Delete my account', 'मेरा अकाउंट मिटाएँ');
  String get deleteAccountTitle => _p(
    'Delete your account for ever?',
    'क्या अकाउंट हमेशा के लिए मिटाना है?',
  );
  String get deleteAccountBody => _p(
    'This removes your driver profile, your mobile number, every trip you posted, and your own reports, joining plans and fare reports. It cannot be undone.',
    'इससे आपकी ड्राइवर प्रोफ़ाइल, मोबाइल नंबर, आपकी डाली गई हर यात्रा, और आपकी अपनी रिपोर्ट, "साथ चलना है" तथा किराया रिपोर्ट मिट जाएँगी। यह वापस नहीं हो सकता।',
  );
  String get deleteAccountKeep => _p(
    'A record that you accepted our Terms may be kept, and backups clear on their own cycle. The Privacy Policy explains this.',
    'आपने शर्तें स्वीकार कीं, इसका रिकॉर्ड रखा जा सकता है, और बैकअप अपने चक्र से साफ़ होते हैं। निजता नीति में यह समझाया गया है।',
  );
  String get deleteForever => _p('Delete for ever', 'हमेशा के लिए मिटाएँ');
  String get deleting => _p('Deleting your data…', 'आपकी जानकारी मिटाई जा रही है…');
  String get deleteDone => _p('Your account has been deleted.', 'आपका अकाउंट मिट गया है।');
  String get deleteNeedsInternet => _p(
    'Deleting an account needs an internet connection. Please try again when you are online.',
    'अकाउंट मिटाने के लिए इंटरनेट ज़रूरी है। ऑनलाइन होने पर फिर कोशिश करें।',
  );

  // Round 5: routes added by travellers and by Ibtidaa Tech
  String get addRoute => _p('Add a route you know', 'अपनी जानकारी का रूट जोड़ें');
  String get addRouteTitle => _p('Add a route', 'रूट जोड़ें');
  String get addRouteIntro => _p(
    'Know a vehicle on this route? Add what you know, so other travellers can see it. Add only what you are sure about.',
    'इस रूट पर कोई गाड़ी चलती है? जो आप जानते हैं वह जोड़ें, ताकि दूसरे यात्री देख सकें। सिर्फ़ वही जोड़ें जिसके बारे में आप पक्के हों।',
  );
  String get addRouteHonesty => _p(
    'Do not guess. A wrong timing can leave somebody waiting at a stop for nothing.',
    'अंदाज़े से न डालें। गलत समय से कोई व्यक्ति स्टॉप पर बेकार इंतज़ार कर सकता है।',
  );
  String get vehicleKind => _p('What kind of vehicle?', 'कौन सी गाड़ी?');
  String get operatorName => _p('Bus service or owner name', 'बस सेवा या मालिक का नाम');
  String get operatorHint => _p('e.g. Sharma Bus Service', 'जैसे शर्मा बस सेवा');
  String get unverified => _p('Unverified', 'असत्यापित');
  String get addedByTraveller =>
      _p('Added by a traveller', 'एक यात्री द्वारा जोड़ा गया');
  String get addedByUs => _p('Added by Ibtidaa Tech', 'Ibtidaa Tech द्वारा जोड़ा गया');
  String get unverifiedExplain => _p(
    'No driver has confirmed this route in the app. The timing may be wrong or out of date. Please check before you rely on it.',
    'इस रूट की पुष्टि किसी चालक ने ऐप में नहीं की है। समय गलत या पुराना हो सकता है। भरोसा करने से पहले जाँच लें।',
  );
  String get routeAdded => _p('Route added. Thank you!', 'रूट जुड़ गया। धन्यवाद!');
  String get deleteRoute => _p('Delete this route', 'यह रूट हटाएँ');
  String get deleteRouteConfirm => _p(
    'Remove this route from the app? Anyone searching will stop seeing it.',
    'इस रूट को ऐप से हटाएँ? खोजने वालों को यह अब नहीं दिखेगा।',
  );
  String get routeDeleted => _p('Route removed', 'रूट हटा दिया गया');
  String get youAddedThis => _p('You added this route', 'यह रूट आपने जोड़ा था');
  String get noResultsAddPrompt => _p(
    'If you know a vehicle on this route, you can add it for others.',
    'अगर आप इस रूट की कोई गाड़ी जानते हैं, तो दूसरों के लिए जोड़ सकते हैं।',
  );

  // Round 4: about
  String get about => _p('About', 'ऐप के बारे में');
  String appVersion(String v) => _p('Version $v', 'संस्करण $v');
  String get madeBy => _p('An Ibtidaa Tech app', 'एक Ibtidaa Tech ऐप');

  // Round 6: reporting a listing
  String get reportProblem => _p('Report a problem', 'शिकायत करें');
  String get reportProblemTitle =>
      _p('Report this listing', 'इस लिस्टिंग की शिकायत करें');
  String get reportProblemIntro => _p(
    'Tell us what is wrong with this listing. This does not go to the driver, and your name is never shown to them.',
    'बताएँ कि इस लिस्टिंग में क्या गलत है। यह चालक के पास नहीं जाती, और आपका नाम उन्हें कभी नहीं दिखाया जाता।',
  );
  String get reportReasonLabel => _p('What is wrong?', 'क्या गलत है?');
  String get reportDetails => _p('Anything else we should know', 'और कुछ बताना चाहें');
  String get reportDetailsHint => _p(
    'e.g. it stopped running last month',
    'जैसे पिछले महीने से बंद है',
  );
  String get reportSend => _p('Send report', 'शिकायत भेजें');
  String get errNeedReason => _p('Choose what is wrong', 'चुनें कि क्या गलत है');
  String get reportSent => _p(
    'Thank you. We have your report.',
    'धन्यवाद। आपकी शिकायत मिल गई।',
  );
  String get reportAlreadySent =>
      _p('You reported this listing', 'आपने इसकी शिकायत कर दी है');
  String get reportPromise => _p(
    'We reply within 24 hours and try to settle it within 15 days. Anything showing a person\'s private information is taken down first.',
    'हम 24 घंटे में जवाब देते हैं और 15 दिन में निपटाने की कोशिश करते हैं। किसी की निजी जानकारी दिखाने वाली बात सबसे पहले हटाई जाती है।',
  );
  String get reportEmergency => _p(
    'If somebody is in danger, call the police on 112. This app cannot help in an emergency.',
    'अगर किसी को खतरा है तो 112 पर पुलिस को कॉल करें। आपात स्थिति में यह ऐप मदद नहीं कर सकता।',
  );

  // Round 6: why somebody is reporting
  String get reasonWrongTiming =>
      _p('The timing is wrong', 'समय गलत है');
  String get reasonNotRunning =>
      _p('This vehicle does not run any more', 'यह गाड़ी अब नहीं चलती');
  String get reasonDoesNotExist =>
      _p('There is no such vehicle or route', 'ऐसी कोई गाड़ी या रूट नहीं है');
  String get reasonWrongFare => _p('The fare is wrong', 'किराया गलत है');
  String get reasonUnsafe => _p(
    'Unsafe or rude behaviour by the driver',
    'चालक का व्यवहार असुरक्षित या अभद्र',
  );
  String get reasonPersonalInfo => _p(
    'It shows somebody\'s personal information',
    'इसमें किसी की निजी जानकारी दिख रही है',
  );
  String get reasonSpam => _p('Spam or advertising', 'स्पैम या विज्ञापन');
  String get reasonDuplicate => _p(
    'The same vehicle is listed twice',
    'एक ही गाड़ी दो बार दी हुई है',
  );
  String get reasonOther => _p('Something else', 'कुछ और');

  // Round 7: the admin area
  String get admin => _p('Admin', 'प्रशासन');
  String get adminQueue => _p('Reports to look at', 'देखने वाली शिकायतें');
  String get adminNoReports => _p(
    'Nothing waiting. Every report has been dealt with.',
    'कुछ बाकी नहीं। सारी शिकायतें निपट गई हैं।',
  );
  String get adminNotAllowed => _p(
    'This account is not an administrator.',
    'यह अकाउंट प्रशासक नहीं है।',
  );
  String get adminOpenListing => _p('Open listing', 'लिस्टिंग खोलें');
  String get adminHideListing => _p('Hide listing', 'लिस्टिंग छिपाएँ');
  String get adminShowListing => _p('Show it again', 'फिर दिखाएँ');
  String get adminDeleteListing => _p('Delete listing', 'लिस्टिंग मिटाएँ');
  String get adminBlockDriver => _p('Block the account', 'अकाउंट बंद करें');
  String get adminUnblockDriver => _p('Unblock the account', 'अकाउंट खोलें');
  String get adminMarkDone => _p('Mark as done', 'निपटा हुआ चिह्नित करें');
  String get adminListingHidden => _p('Listing hidden', 'लिस्टिंग छिप गई');
  String get adminListingShown => _p('Listing is visible again', 'लिस्टिंग फिर दिख रही है');
  String get adminListingDeleted => _p('Listing deleted', 'लिस्टिंग मिट गई');
  String get adminListingGone => _p(
    'That listing has already been deleted.',
    'वह लिस्टिंग पहले ही मिट चुकी है।',
  );
  String get adminMarkedDone => _p('Marked as done', 'निपटा हुआ चिह्नित');
  String adminBlocked(int hidden) => _p(
    'Account blocked. $hidden listing(s) hidden.',
    'अकाउंट बंद। $hidden लिस्टिंग छिपा दी गईं।',
  );
  String get adminUnblocked => _p(
    'Account unblocked. Their old listings stay hidden until they resume each one.',
    'अकाउंट खुल गया। उनकी पुरानी लिस्टिंग तब तक छिपी रहेंगी जब तक वे खुद हर एक चालू न करें।',
  );
  String get adminDeleteConfirm => _p(
    'Delete this listing for everybody? This cannot be undone. Hiding it is usually enough.',
    'यह लिस्टिंग सबके लिए मिटाएँ? यह वापस नहीं हो सकता। आमतौर पर छिपाना ही काफ़ी है।',
  );
  String get adminBlockConfirm => _p(
    'Block this account and hide every listing it posted? They will not be able to post or update anything.',
    'यह अकाउंट बंद करें और उसकी सारी लिस्टिंग छिपाएँ? वे कुछ भी डाल या बदल नहीं पाएँगे।',
  );
  String get adminReportedBy => _p('Reported by', 'शिकायत करने वाला');
  String get adminDriverPosted => _p('Driver\'s own', 'चालक की अपनी');

  // Round 8: a driver claiming a route somebody added
  String get claimRoute => _p('This is my vehicle', 'यह गाड़ी मेरी है');
  String get claimRouteExplain => _p(
    'Post this route as your own, with your vehicle and your timings. Check every detail before saving — it is somebody else\'s guess until you correct it. The old unverified listing is hidden once yours is saved.',
    'इस रूट को अपनी गाड़ी और अपने समय के साथ खुद डालें। सेव करने से पहले हर बात जाँच लें — जब तक आप सुधार न करें यह किसी और का अंदाज़ा है। आपका सेव होने पर पुरानी असत्यापित लिस्टिंग छिप जाएगी।',
  );
  String get claimRouteTitle => _p('Post this route as yours', 'इस रूट को अपना बनाकर डालें');
  String get claimDone => _p(
    'Posted. The unverified listing is hidden.',
    'डाल दिया गया। असत्यापित लिस्टिंग छिप गई।',
  );
  // Round 9: browsing a district, modes, and the credit line
  String get designedBy => _p(
    'Designed and developed by Ibtidaa Tech',
    'Ibtidaa Tech द्वारा डिज़ाइन और विकसित',
  );
  String get chooseAreaTitle =>
      _p('Where do you travel?', 'आप कहाँ सफ़र करते हैं?');
  String get chooseAreaWhy => _p(
    'Pick your state and district and the app will show you the vehicles running there. You can still search any route.',
    'अपना राज्य और ज़िला चुनें, ऐप आपको वहाँ चलने वाली गाड़ियाँ दिखाएगा। आप कोई भी रूट खोज भी सकते हैं।',
  );
  String get chooseStateDistrict =>
      _p('Choose state and district', 'राज्य और ज़िला चुनें');
  String get chooseAreaSave => _p('Show me the vehicles', 'गाड़ियाँ दिखाएँ');
  String get chooseAreaSkip => _p('Skip for now', 'अभी छोड़ें');
  String get chooseAreaPrivate => _p(
    'Saved on your phone only. We never ask for your location.',
    'यह सिर्फ़ आपके फ़ोन में रहता है। हम आपकी लोकेशन कभी नहीं माँगते।',
  );
  String get change => _p('Change', 'बदलें');
  String routesIn(String area) => _p('Vehicles in $area', '$area की गाड़ियाँ');
  String routesInCount(int n) =>
      _p('$n route(s) posted here', 'यहाँ $n रूट डाले गए हैं');
  String get noAreaYet => _p(
    'Choose your district and the app will list the vehicles running there.',
    'अपना ज़िला चुनें, ऐप वहाँ चलने वाली गाड़ियाँ दिखा देगा।',
  );
  String get noRoutesInArea => _p(
    'No routes posted in this district yet. If you know one, add it — you will be the first.',
    'इस ज़िले में अभी कोई रूट नहीं डाला गया। अगर आप कोई जानते हैं तो जोड़ें — आप पहले होंगे।',
  );
  String get mode => _p('Open the app as', 'ऐप इस रूप में खोलें');
  String get modePassenger => _p('Passenger', 'यात्री');
  String get modeDriver => _p('Driver', 'चालक');
  String get modeWhy => _p(
    'Only decides which screen opens first. Both are always one tap away — a driver travels as a passenger too.',
    'यह सिर्फ़ तय करता है कि पहले कौन सी स्क्रीन खुले। दोनों हमेशा एक टैप दूर हैं — चालक भी यात्री बनकर सफ़र करता है।',
  );
  String get searchRoutes => _p('Search routes', 'रूट खोजें');

  String get claimOldStays => _p(
    'Your trip is posted, but the old listing could not be hidden. Please report it so we remove it.',
    'आपकी यात्रा डल गई, लेकिन पुरानी लिस्टिंग छिप नहीं सकी। कृपया उसकी शिकायत करें ताकि हम हटा दें।',
  );
}
