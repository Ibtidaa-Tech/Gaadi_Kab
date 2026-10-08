import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../services/auth_service.dart';
import '../../services/legal_service.dart';
import '../../ui/errors.dart';
import '../../widgets/language_toggle.dart';
import 'legal_document_screen.dart';

/// Stands in front of the whole app. Nobody gets past it until they have
/// accepted the current Terms and Privacy Policy. When a new version is
/// published (kLegalVersion goes up) everyone is asked again.
class ConsentGate extends StatefulWidget {
  const ConsentGate({super.key, required this.child});

  final Widget child;

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  late Future<int> _accepted = LegalService.instance.acceptedVersion();

  void _onAccepted() {
    // A block body, not `setState(() => _accepted = ...)`. An arrow body
    // returns the value it assigns, which here is a Future, and setState
    // rejects a callback that returns a Future - so the screen never moved on.
    setState(() {
      _accepted = Future<int>.value(kLegalVersion);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _accepted,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.data! >= kLegalVersion) return widget.child;
        return ConsentScreen(
          isUpdate: snap.data! > 0,
          onAccepted: _onAccepted,
        );
      },
    );
  }
}

class ConsentScreen extends StatefulWidget {
  const ConsentScreen({
    super.key,
    required this.isUpdate,
    required this.onAccepted,
  });

  /// true when the person accepted an older version before.
  final bool isUpdate;
  final VoidCallback onAccepted;

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _checked = false;
  bool _saving = false;

  Future<void> _accept() async {
    final s = S.of(context);
    if (!_checked) {
      showSnack(context, s.mustAccept);
      return;
    }
    setState(() => _saving = true);
    await LegalService.instance.accept();
    // If someone is already signed in on this phone, record it against the
    // account too. Signing in later records it at that point. Nothing here
    // may stop the person getting into the app, so it is all best effort.
    try {
      final uid = AuthService.instance.currentUser?.uid;
      if (uid != null) await LegalService.instance.recordForUser(uid);
    } catch (_) {
      // Consent is already saved on the phone.
    }
    if (!mounted) return;
    setState(() => _saving = false);
    widget.onAccepted();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: EdgeInsets.only(right: 8, top: 4),
                child: LanguageToggle(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                children: [
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/logo.png',
                        width: 88,
                        height: 88,
                        // If the icon is ever missing, the words still work.
                        errorBuilder: (context, error, stack) =>
                            const SizedBox(height: 8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.isUpdate ? s.updatedDocsTitle : s.welcomeTitle,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.welcomeTagline,
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Text(s.beforeYouStart, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  _Point(Icons.dashboard_outlined, s.pointNoticeBoard),
                  _Point(Icons.report_gmailerrorred_outlined, s.pointNotVerified,
                      warn: true),
                  _Point(Icons.phone_in_talk_outlined, s.pointConfirm, warn: true),
                  _Point(Icons.nightlight_outlined, s.pointSafety, warn: true),
                  _Point(Icons.business_outlined, s.pointNotOperator),
                  _Point(Icons.public, s.pointPublic),
                  _Point(Icons.search, s.pointSearchFree),
                  _Point(Icons.cake_outlined, s.pointAge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.gavel_outlined, size: 18),
                        onPressed: () =>
                            LegalDocumentScreen.open(context, LegalDoc.terms),
                        label: Text(s.readTerms),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.lock_outline, size: 18),
                        onPressed: () =>
                            LegalDocumentScreen.open(context, LegalDoc.privacy),
                        label: Text(s.readPrivacy),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Material(
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheckboxListTile(
                      value: _checked,
                      onChanged: (v) => setState(() => _checked = v ?? false),
                      title: Text(
                        s.acceptCheckbox,
                        style: theme.textTheme.bodyMedium,
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: (_checked && !_saving) ? _accept : null,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(s.continueButton),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.icon, this.text, {this.warn = false});

  final IconData icon;
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = warn ? theme.colorScheme.error : theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: warn
                  ? theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    )
                  : theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
