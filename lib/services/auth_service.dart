import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import 'admin_service.dart';
import 'legal_service.dart';

/// Google sign-in for drivers.
/// - Web: Firebase's own popup (google_sign_in's authenticate() is not
///   supported on web).
/// - Android: google_sign_in 7 (Credential Manager). Needs the app's SHA-1 in
///   Firebase and a web OAuth client in google-services.json (README step 4).
/// Travellers never need to sign in.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // google_sign_in must be initialised exactly once, and awaited.
  Future<void>? _googleInit;
  Future<void> _ensureGoogleInit() =>
      _googleInit ??= GoogleSignIn.instance.initialize();

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Returns the signed-in user, or null if the person cancelled.
  /// Throws on real failures.
  Future<User?> signInWithGoogle() async {
    if (kIsWeb) {
      final result = await _auth.signInWithPopup(GoogleAuthProvider());
      _recordConsent(result.user);
      return result.user;
    }
    await _ensureGoogleInit();
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google did not return an ID token.');
    }
    final result = await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
    _recordConsent(result.user);
    return result.user;
  }

  /// The person already accepted the documents before reaching this screen.
  /// Once they have an account, record it against the account as well, so
  /// the proof is not only on one phone. Never blocks sign-in.
  void _recordConsent(User? user) {
    if (user == null) return;
    unawaited(LegalService.instance.recordForUser(user.uid));
  }

  Future<void> signOut() async {
    // So the next person to sign in on this phone is not answered with the
    // previous person's admin status.
    AdminService.instance.clear();
    if (!kIsWeb) {
      await _ensureGoogleInit();
      await GoogleSignIn.instance.signOut();
    }
    await _auth.signOut();
  }
}
