import 'package:flutter/material.dart';

import 'l10n/strings.dart';
import 'screens/legal/consent_gate.dart';
import 'screens/mode_home.dart';

class GaadiKabApp extends StatelessWidget {
  const GaadiKabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return LangScope(
      notifier: appLang,
      child: MaterialApp(
        title: 'Gaadi Kab?',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B6E4F)),
          useMaterial3: true,
          inputDecorationTheme: const InputDecorationThemeData(
            border: OutlineInputBorder(),
          ),
        ),
        // Nobody reaches the app until the Terms and Privacy Policy have
        // been accepted, and again whenever a new version is published.
        home: const ConsentGate(child: ModeHome()),
      ),
    );
  }
}
