import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/strings.dart';

/// Which legal documents the app is on. Bump this whenever a new version of
/// the Privacy Policy or Terms is published, and add the new files under
/// assets/legal/ without touching the old ones (see VERSIONING.md).
/// Everyone is asked to accept again when this number goes up.
const int kLegalVersion = 1;

enum LegalDoc { privacy, terms }

/// Reads the bundled legal documents and remembers whether the person has
/// accepted them.
class LegalService {
  LegalService._();
  static final LegalService instance = LegalService._();

  static const String _acceptedKey = 'acceptedLegalVersion';

  final Map<String, String> _cache = {};

  String assetPath(LegalDoc doc, AppLang lang) {
    final name = doc == LegalDoc.privacy ? 'privacy' : 'terms';
    final code = lang == AppLang.hi ? 'hi' : 'en';
    return 'assets/legal/$name-v$kLegalVersion-$code.md';
  }

  /// The document text. Falls back to English if a translation is missing.
  Future<String> read(LegalDoc doc, AppLang lang) async {
    final path = assetPath(doc, lang);
    final cached = _cache[path];
    if (cached != null) return cached;
    String text;
    try {
      text = await rootBundle.loadString(path);
    } catch (_) {
      text = await rootBundle.loadString(assetPath(doc, AppLang.en));
    }
    _cache[path] = text;
    return text;
  }

  /// The version the person last accepted on this phone, or 0.
  Future<int> acceptedVersion() async {
    try {
      return await SharedPreferencesAsync().getInt(_acceptedKey) ?? 0;
    } catch (_) {
      // If we cannot read it, ask again. Better than letting someone in
      // without a record of consent.
      return 0;
    }
  }

  Future<void> accept() async {
    try {
      await SharedPreferencesAsync().setInt(_acceptedKey, kLegalVersion);
    } catch (_) {
      // Not fatal: they will be asked again next time.
    }
  }

  /// Records consent against the account once someone signs in, so there is
  /// proof on the server and not only on one phone. Best effort.
  Future<void> recordForUser(String uid) async {
    try {
      await FirebaseFirestore.instance
          .collection('consents')
          .doc(uid)
          .set(<String, dynamic>{
            'version': kLegalVersion,
            'acceptedAt': FieldValue.serverTimestamp(),
            'v': 1,
          });
    } catch (_) {
      // Consent is already recorded on the phone; do not block sign-in.
    }
  }
}
