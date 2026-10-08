import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';

import '../l10n/strings.dart';

/// Turns an exception into a short message for a SnackBar or error text.
/// The raw code is kept in brackets so a screenshot tells us what happened.
String friendlyError(S s, Object error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return '${s.noPermission} [${error.code}]';
      case 'failed-precondition':
        // Firestore returns this when a query's composite index is missing.
        return '${s.searchIndexMissing} [${error.code}]';
      default:
        return '${s.somethingWentWrong} [${error.code}]';
    }
  }
  return '${s.somethingWentWrong} [$error]';
}

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
