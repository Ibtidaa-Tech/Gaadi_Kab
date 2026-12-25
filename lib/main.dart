import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' as fs;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'data/india_places.dart';
import 'data/timetables.dart';
import 'firebase_options.dart';
import 'kit/brand.dart';
import 'kit/shell.dart';
import 'l10n/strings.dart';
import 'notify.dart';
import 'screens/home_shell.dart';
import 'screens/legal/welcome_screen.dart';
import 'services/config_service.dart';
import 'state.dart';

final AppInfo kApp = AppInfo(
  name: 'GaadiTime',
  slug: 'gaaditime',
  taglineOf: () => tr(
    'From e-rickshaw to train, know when it leaves',
    'ई-रिक्शा से ट्रेन तक, जानें कब निकलेगी',
    'ای رکشا سے ٹرین تک، جانیں کب نکلے گی',
  ),
  shareLineOf: () => tr(
    'I use GaadiTime for metro, local train, bus and e-rickshaw timings. It works offline.',
    'मैं मेट्रो, लोकल ट्रेन, बस और ई-रिक्शा के समय के लिए GaadiTime इस्तेमाल करता/करती हूँ। यह ऑफ़लाइन चलता है।',
    'میں میٹرو، لوکل ٹرین، بس اور ای رکشا کے وقت کے لیے GaadiTime استعمال کرتا/کرتی ہوں۔ یہ آف لائن چلتی ہے۔',
  ),
  accent: const Color(0xFF9BE03A),
  accentInk: const Color(0xFF3F7A0B),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initBrand(kApp);
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Most likely setup.bat has not been run yet.
    runApp(_NotSetUp('$e'));
    return;
  }

  // Crash reports go to Firebase on Android only, and not from test builds.
  if (!kIsWeb) {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      !kDebugMode,
    );
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }
  // Routes seen once stay readable with no signal.
  fs.FirebaseFirestore.instance.settings = const fs.Settings(
    persistenceEnabled: true,
  );

  await IndiaPlaces.load();
  await Timetables.instance.init();
  gt.load();
  await Notify.init();
  unawaited(gt.rearm());
  unawaited(ConfigService.instance.load());
  onRestored = () {
    gt.load();
    unawaited(gt.rearm());
  };
  runApp(
    BrandApp(
      info: kApp,
      home: (_) => WelcomeGate(home: (_) => const HomeShell()),
    ),
  );
}

class _NotSetUp extends StatelessWidget {
  const _NotSetUp(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Text(
              'GaadiTime could not start. Run setup.bat once, then build again.\n\n$message',
            ),
          ),
        ),
      ),
    ),
  );
}
