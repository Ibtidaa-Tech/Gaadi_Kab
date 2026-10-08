import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/india_places.dart';
import 'firebase_options.dart';
import 'services/settings_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Most likely `flutterfire configure` has not been run yet.
    runApp(SetupErrorApp(message: e.toString()));
    return;
  }

  // Crash reporting (Android). Crashlytics has no web support; on web,
  // errors only go to the browser console.
  if (!kIsWeb) {
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
      !kDebugMode,
    );
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  // Keep trips already seen available with no signal.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );

  // Built-in states / districts / towns (bundled, works offline).
  await IndiaPlaces.load();

  // Hindi / English as last chosen on this phone.
  await SettingsService.loadLanguage();

  // Passenger or driver home, and the chosen district, as last left here.
  // Loaded before the first frame so nobody sees the wrong home screen.
  await SettingsService.loadHomeSettings();

  runApp(const GaadiKabApp());
}

/// Shown instead of the app when Firebase can't start.
class SetupErrorApp extends StatelessWidget {
  const SetupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                'Gaadi Kab? could not start.\n\n$message',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
