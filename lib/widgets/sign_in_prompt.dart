import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/auth_service.dart';
import '../ui/errors.dart';

/// Returns the signed-in user, asking a traveller to sign in with Google
/// first if needed. Returns null if they cancel.
/// Browsing never needs this - only reporting, joining and fares do.
Future<User?> ensureSignedIn(BuildContext context) async {
  final current = AuthService.instance.currentUser;
  if (current != null) return current;
  final s = S.of(context);
  final go = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(s.signInToContinue),
      content: Text(s.signInWhy),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(s.signInWithGoogle),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return null;
  try {
    return await AuthService.instance.signInWithGoogle();
  } catch (e) {
    if (context.mounted) {
      showSnack(context, '${s.signInFailed} ${friendlyError(s, e)}');
    }
    return null;
  }
}
