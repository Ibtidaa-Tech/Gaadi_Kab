import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// Whether the signed-in person is an administrator, which means a document
/// exists at `admins/{uid}`. Those are created by hand in the Firebase
/// console; no client can write them (see firestore.rules).
///
/// Used only to label a route added by Ibtidaa Tech differently from one
/// added by a traveller. Nothing security-critical rests on this answer:
/// the rules check admin status again on the server.
class AdminService {
  AdminService._();
  static final AdminService instance = AdminService._();

  final Map<String, bool> _cache = {};

  Future<bool> isAdmin() async {
    final uid = AuthService.instance.currentUser?.uid;
    if (uid == null) return false;
    final cached = _cache[uid];
    if (cached != null) return cached;
    try {
      final snap = await FirebaseFirestore.instance
          .collection('admins')
          .doc(uid)
          .get();
      return _cache[uid] = snap.exists;
    } catch (_) {
      // Offline, or not allowed to look: treat as an ordinary traveller.
      return false;
    }
  }

  /// Forgets what was cached, so a fresh sign-in is not answered for the
  /// previous person.
  void clear() => _cache.clear();
}
