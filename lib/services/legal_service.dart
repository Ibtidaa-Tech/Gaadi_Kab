import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../kit/store.dart';
import '../l10n/strings.dart';

/// Which legal documents the app is on. Bump this whenever a new version of
/// the Privacy Policy or Terms is published, and add the new files under
/// assets/legal/ without touching the old ones.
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
    return 'assets/legal/$name-v$kLegalVersion-${lang.name}.md';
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

  /// The version this phone has accepted, 0 for none.
  int get accepted => Store.integer(_acceptedKey) ?? 0;

  void accept() => Store.put(_acceptedKey, kLegalVersion);

  /// proof on the server and not only on one phone. Best effort.
  Future<void> recordForUser(String uid) async {
    try {
      await FirebaseFirestore.instance.collection('consents').doc(uid).set(
        <String, dynamic>{
          'version': kLegalVersion,
          'acceptedAt': FieldValue.serverTimestamp(),
          'v': 1,
        },
      );
    } catch (_) {
      // Consent is already recorded on the phone; do not block sign-in.
    }
  }
}
