import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Firestore saves a write on the phone at once, but its Future only
/// completes when the server confirms. With no signal that can take forever,
/// which left Save buttons spinning.
///
/// Waits up to [wait] for the server:
/// - true  = confirmed by the server;
/// - false = saved on the phone, Firestore uploads it when back online.
/// Server errors that arrive in time (e.g. permission-denied) are thrown.
Future<bool> commitWrite(
  Future<void> write, {
  Duration wait = const Duration(seconds: 6),
}) async {
  try {
    await write.timeout(wait);
    return true;
  } on TimeoutException {
    // If the queued write fails later, report it instead of losing it.
    unawaited(
      write.then<void>(
        (_) {},
        onError: (Object e, StackTrace st) {
          if (!kIsWeb) {
            FirebaseCrashlytics.instance.recordError(e, st);
          }
          debugPrint('Queued write failed: $e');
        },
      ),
    );
    return false;
  }
}
