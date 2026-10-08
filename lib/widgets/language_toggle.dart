import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/settings_service.dart';

/// App-bar button that flips Hindi <-> English (remembered on the phone).
class LanguageToggle extends StatelessWidget {
  const LanguageToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return TextButton(
      onPressed: () {
        final next = appLang.value == AppLang.hi ? AppLang.en : AppLang.hi;
        appLang.value = next;
        unawaited(SettingsService.saveLanguage(next));
      },
      child: Text(s.switchLanguage),
    );
  }
}
