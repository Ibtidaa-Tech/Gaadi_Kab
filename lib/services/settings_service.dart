import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';
import '../models/area.dart';

/// Which home screen a person opens on. A driver is often a passenger too,
/// so this is a preference, not a role: both sides stay one tap away.
enum AppMode { passenger, driver }

/// The mode this phone opens in. Loaded once at startup.
final ValueNotifier<AppMode> appMode = ValueNotifier<AppMode>(
  AppMode.passenger,
);

/// The state and district whose routes the home screen lists. Kept on the
/// phone only — it never reaches us, and nobody is asked for a location
/// permission. Empty until the person chooses one, which they may skip.
final ValueNotifier<Area> homeArea = ValueNotifier<Area>(Area.empty);

/// Small on-phone settings: the chosen language (round 3), the home district
/// and the passenger/driver mode (round 9).
/// Never throws - a failure just means the setting isn't remembered.
class SettingsService {
  SettingsService._();

  static const String _langKey = 'lang';
  static const String _modeKey = 'mode';
  static const String _stateKey = 'homeState';
  static const String _districtKey = 'homeDistrict';

  /// Set once the person has either chosen a district or skipped the
  /// question, so they are never asked twice.
  static const String _askedKey = 'homeAreaAsked';

  /// Applies the saved language, if any, to [appLang].
  static Future<void> loadLanguage() async {
    try {
      final saved = await SharedPreferencesAsync().getString(_langKey);
      if (saved == AppLang.hi.name) appLang.value = AppLang.hi;
      if (saved == AppLang.en.name) appLang.value = AppLang.en;
    } catch (_) {
      // Keep the phone's language.
    }
  }

  static Future<void> saveLanguage(AppLang lang) async {
    try {
      await SharedPreferencesAsync().setString(_langKey, lang.name);
    } catch (_) {
      // Not critical.
    }
  }

  /// Applies the saved mode and home district. Called once from main(), so
  /// the first frame is already the right home screen.
  static Future<void> loadHomeSettings() async {
    try {
      final prefs = SharedPreferencesAsync();
      final mode = await prefs.getString(_modeKey);
      if (mode == AppMode.driver.name) appMode.value = AppMode.driver;
      final state = await prefs.getString(_stateKey) ?? '';
      final district = await prefs.getString(_districtKey) ?? '';
      final area = Area(state: state, district: district);
      if (area.isComplete) homeArea.value = area;
    } catch (_) {
      // Start as a passenger with no district chosen.
    }
  }

  static Future<void> saveMode(AppMode mode) async {
    appMode.value = mode;
    try {
      await SharedPreferencesAsync().setString(_modeKey, mode.name);
    } catch (_) {
      // Not critical.
    }
  }

  static Future<void> saveHomeArea(Area area) async {
    homeArea.value = area;
    try {
      final prefs = SharedPreferencesAsync();
      await prefs.setString(_stateKey, area.state);
      await prefs.setString(_districtKey, area.district);
      await prefs.setBool(_askedKey, true);
    } catch (_) {
      // Not critical: they will be asked again next time.
    }
  }

  /// True once the person has chosen a district or skipped the question.
  static Future<bool> homeAreaAsked() async {
    try {
      return await SharedPreferencesAsync().getBool(_askedKey) ?? false;
    } catch (_) {
      return true; // Never block the app on a preferences failure.
    }
  }

  /// Remembers that they were asked and chose not to answer.
  static Future<void> skipHomeArea() async {
    try {
      await SharedPreferencesAsync().setBool(_askedKey, true);
    } catch (_) {
      // Not critical.
    }
  }
}
