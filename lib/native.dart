// Small bridge to Android (see MainActivity.kt). Everything here is an extra:
// where it is missing, the app works without it.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'l10n/strings.dart';

class Native {
  static const MethodChannel _c = MethodChannel(
    'com.ibtidaatech.gaaditime/native',
  );

  static Future<T?> _call<T>(String m, [Object? a]) async {
    if (kIsWeb) return null;
    try {
      return await _c.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  static String get _voice => switch (appLang.value) {
    AppLang.en => 'en-IN',
    AppLang.hi => 'hi-IN',
    AppLang.ur => 'ur-IN',
  };

  static Future<String?> zone() => _call<String>('zone');

  /// The app's own folder, for downloaded timetables.
  static Future<String?> folder() => _call<String>('folder');

  /// "1.0.0 (1)"
  static Future<String?> version() => _call<String>('version');

  /// Reads a text aloud in the app's language.
  static void speak(String text) =>
      _call<void>('speak', <String, String>{'text': text, 'lang': _voice});
  static void hush() => _call<void>('hush');

  /// Opens the phone's own "speak now" box. The app never touches the
  /// microphone itself. Null when nothing was heard.
  static Future<String?> listen(String prompt) => _call<String>(
    'listen',
    <String, String>{'prompt': prompt, 'lang': _voice},
  );
}
