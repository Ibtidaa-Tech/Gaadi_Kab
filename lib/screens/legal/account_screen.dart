import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../l10n/strings.dart';
import '../../services/account_deletion_service.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../services/settings_service.dart';
import '../../services/legal_service.dart';
import '../../ui/errors.dart';
import '../../widgets/language_toggle.dart';
import '../../widgets/made_by.dart';
import '../admin/admin_screen.dart';
import 'legal_document_screen.dart';

/// Settings and account. Reached from the overflow menu on the home screen.
/// This is where "Delete my account" lives, which is where Google Play
/// expects to find it.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
    );
  }

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final Stream<User?> _authStream = AuthService.instance.authStateChanges();
  bool _busy = false;

  Future<void> _confirmDelete(String uid) async {
    final s = S.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(s.deleteAccountTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.deleteAccountBody),
            const SizedBox(height: 12),
            Text(
              s.deleteAccountKeep,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.deleteForever),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;

    setState(() => _busy = true);
    showSnack(context, s.deleting);
    try {
      await AccountDeletionService.instance.deleteEverything(uid);
      if (!mounted) return;
      showSnack(context, s.deleteDone);
    } catch (e) {
      if (!mounted) return;
      // Deletion reads before it writes, so with no signal it cannot run.
      final offline = e is FirebaseException && e.code == 'unavailable';
      showSnack(context, offline ? s.deleteNeedsInternet : friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.about),
        actions: const [LanguageToggle()],
      ),
      body: SafeArea(
        child: StreamBuilder<User?>(
          stream: _authStream,
          builder: (context, snap) {
            final user = snap.data;
            return ListView(
              children: [
                ListTile(
                  leading: const Icon(Icons.gavel_outlined),
                  title: Text(s.termsAndConditions),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      LegalDocumentScreen.open(context, LegalDoc.terms),
                ),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: Text(s.privacyPolicy),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      LegalDocumentScreen.open(context, LegalDoc.privacy),
                ),
                const Divider(),
                // Which home screen opens. Not a role: both sides stay one
                // tap apart, because a driver travels as a passenger too.
                const _ModePicker(),
                const Divider(),
                // Only an administrator sees this. The menu item is a
                // convenience, not a permission: firestore.rules refuses the
                // complaints queue to everybody else.
                if (user != null) _AdminTile(key: ValueKey(user.uid)),
                if (user != null) ...[
                  ListTile(
                    leading: const Icon(Icons.account_circle_outlined),
                    title: Text(user.email ?? user.displayName ?? ''),
                    subtitle: Text(s.driver),
                  ),
                  ListTile(
                    leading: const Icon(Icons.logout),
                    title: Text(s.signOut),
                    onTap: _busy
                        ? null
                        : () => AuthService.instance.signOut(),
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.delete_forever_outlined,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: Text(
                      s.deleteAccount,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    onTap: _busy ? null : () => _confirmDelete(user.uid),
                  ),
                  const Divider(),
                ],
                const _AboutTile(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    s.grievanceContact,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const MadeBy(padding: EdgeInsets.fromLTRB(16, 8, 16, 24)),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The way into the admin area, shown only to an administrator.
/// One cached document read per sign-in (see AdminService).
/// The passenger / driver switch. Stored on the phone only, like the
/// language, and applied at once — the app root listens to [appMode].
class _ModePicker extends StatelessWidget {
  const _ModePicker();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return ValueListenableBuilder<AppMode>(
      valueListenable: appMode,
      builder: (context, mode, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.mode, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<AppMode>(
              segments: [
                ButtonSegment(
                  value: AppMode.passenger,
                  icon: const Icon(Icons.person_outline),
                  label: Text(s.modePassenger),
                ),
                ButtonSegment(
                  value: AppMode.driver,
                  icon: const Icon(Icons.directions_bus),
                  label: Text(s.modeDriver),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (sel) =>
                  SettingsService.saveMode(sel.first),
            ),
            const SizedBox(height: 4),
            Text(s.modeWhy, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Keyed on the signed-in uid by the caller, so a different account runs
/// the check again. AdminService is cleared on sign-out, so no answer is
/// ever carried from one account to the next.
class _AdminTile extends StatefulWidget {
  const _AdminTile({super.key});

  @override
  State<_AdminTile> createState() => _AdminTileState();
}

class _AdminTileState extends State<_AdminTile> {
  // In state, not in build: a Future created during build would restart the
  // check on every rebuild.
  late final Future<bool> _isAdmin = AdminService.instance.isAdmin();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _isAdmin,
      builder: (context, snap) {
        if (snap.data != true) return const SizedBox.shrink();
        return ListTile(
          leading: const Icon(Icons.admin_panel_settings_outlined),
          title: Text(S.of(context).admin),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => AdminScreen.open(context),
        );
      },
    );
  }
}

class _AboutTile extends StatelessWidget {
  const _AboutTile();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snap) {
        final info = snap.data;
        return ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(s.madeBy),
          // The version is read at run time, never written down by hand.
          subtitle: info == null
              ? null
              : Text(s.appVersion('${info.version}+${info.buildNumber}')),
        );
      },
    );
  }
}
