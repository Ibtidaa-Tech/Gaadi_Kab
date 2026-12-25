import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';

import '../../data/timetables.dart';
import '../../kit/brand.dart';
import '../../kit/widgets.dart';
import '../../l10n/strings.dart';
import '../../native.dart';
import '../../services/account_deletion_service.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../services/config_service.dart';
import '../../services/legal_service.dart';
import '../../ui/errors.dart';
import '../../widgets/sign_in_prompt.dart';
import '../admin/admin_screen.dart';
import '../common.dart';
import '../driver/driver_gate.dart';
import 'legal_document_screen.dart';

/// Account, where the timings come from, and the legal papers.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final Stream<User?> _auth = AuthService.instance.authStateChanges();
  final Future<String?> _version = Native.version();
  bool _busy = false;

  Future<void> _delete(String uid) async {
    final S s = S.of(context);
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: Text(s.deleteAccountTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(s.deleteAccountBody),
            const SizedBox(height: 12),
            Note(s.deleteAccountKeep),
            const SizedBox(height: 8),
            Note(
              tr(
                'Google will ask you to sign in once more.',
                'Google एक बार फिर साइन-इन करने को कहेगा।',
                'Google ایک بار پھر سائن اِن کرنے کو کہے گا۔',
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(d).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(d, true),
            child: Text(s.deleteForever),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    showSnack(context, s.deleting);
    try {
      final int? n = await AccountDeletionService.instance.deleteEverything(
        uid,
      );
      if (mounted && n != null) showSnack(context, s.deleteDone);
    } catch (e) {
      if (!mounted) return;
      final bool offline = e is FirebaseException && e.code == 'unavailable';
      showSnack(context, offline ? s.deleteNeedsInternet : friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    final Color red = Theme.of(context).colorScheme.error;
    Widget row(
      IconData i,
      String t,
      VoidCallback? f, {
      String? sub,
      Color? color,
      bool out = false,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(i, color: color),
      title: Text(
        t,
        style: TextStyle(fontWeight: FontWeight.w600, color: color),
      ),
      subtitle: sub == null ? null : Text(sub),
      trailing: out ? const Icon(Icons.north_east, size: 18) : null,
      onTap: f,
    );
    final Map<String, PackInfo> credits = <String, PackInfo>{
      for (final City c in Timetables.instance.cities)
        for (final PackInfo p in Timetables.instance.packsOf(c.id)) p.credit: p,
    };
    return ToolPage(
      title: tr(
        'Account and about',
        'अकाउंट और ऐप के बारे में',
        'اکاؤنٹ اور ایپ کے بارے میں',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StreamBuilder<User?>(
            stream: _auth,
            initialData: AuthService.instance.currentUser,
            builder: (BuildContext context, AsyncSnapshot<User?> snap) {
              final User? u = snap.data;
              if (u == null) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Note(s.signInWhy),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => ensureSignedIn(context),
                      icon: const Icon(Icons.login),
                      label: Text(s.signInWithGoogle),
                    ),
                  ],
                );
              }
              return Column(
                children: <Widget>[
                  row(
                    Icons.account_circle_outlined,
                    u.displayName ?? u.email ?? '',
                    null,
                    sub: u.email,
                  ),
                  FutureBuilder<bool>(
                    key: ValueKey<String>(u.uid),
                    future: AdminService.instance.isAdmin(),
                    builder: (_, AsyncSnapshot<bool> a) => a.data == true
                        ? row(
                            Icons.admin_panel_settings_outlined,
                            s.admin,
                            () => AdminScreen.open(context),
                          )
                        : const SizedBox.shrink(),
                  ),
                  row(
                    Icons.logout,
                    s.signOut,
                    _busy ? null : AuthService.instance.signOut,
                  ),
                  row(
                    Icons.delete_forever_outlined,
                    s.deleteAccount,
                    _busy ? null : () => _delete(u.uid),
                    color: red,
                  ),
                ],
              );
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: ConfigService.instance.driversOn,
            builder: (_, bool on, _) => on
                ? row(
                    Icons.directions_bus_outlined,
                    s.forDrivers,
                    () => push(context, const DriverGate()),
                  )
                : const SizedBox.shrink(),
          ),
          SectionTitle(
            tr(
              'Where the timings come from',
              'समय कहाँ से आते हैं',
              'وقت کہاں سے آتے ہیں',
            ),
          ),
          Note(
            tr(
              'GaadiTime is made by Ibtidaa Tech. It is not a government app and is not linked to Indian Railways, any metro, bus company or transport department. City timetables are planned timings from the open data below. Everything else is added by people.',
              'GaadiTime को Ibtidaa Tech ने बनाया है। यह सरकारी ऐप नहीं है और भारतीय रेल, किसी मेट्रो, बस कंपनी या परिवहन विभाग से जुड़ा नहीं है। शहरों के टाइमटेबल नीचे दिए खुले डेटा के तय समय हैं। बाकी सब लोगों ने जोड़ा है।',
              'GaadiTime کو Ibtidaa Tech نے بنایا ہے۔ یہ سرکاری ایپ نہیں ہے اور بھارتی ریل، کسی میٹرو، بس کمپنی یا ٹرانسپورٹ محکمے سے جڑی نہیں ہے۔ شہروں کے ٹائم ٹیبل نیچے دیے کھلے ڈیٹا کے مقررہ وقت ہیں۔ باقی سب لوگوں نے جوڑا ہے۔',
            ),
          ),
          const SizedBox(height: 8),
          for (final PackInfo p in credits.values)
            row(
              Icons.dataset_outlined,
              p.credit,
              () => openUrl(p.licenceUrl),
              sub: p.licence,
              out: true,
            ),
          row(
            Icons.folder_open,
            tr(
              'Download the timetable data',
              'टाइमटेबल का डेटा डाउनलोड करें',
              'ٹائم ٹیبل کا ڈیٹا ڈاؤن لوڈ کریں',
            ),
            () => openUrl(
              'https://github.com/Ibtidaa-Tech/Gaadi_Kab/tree/main/data',
            ),
            sub: tr(
              'Free to reuse under its open licence',
              'खुले लाइसेंस के तहत फिर इस्तेमाल कर सकते हैं',
              'کھلے لائسنس کے تحت دوبارہ استعمال کر سکتے ہیں',
            ),
            out: true,
          ),
          row(
            Icons.location_city,
            tr(
              'State, district and town names: Local Government Directory, Government of India',
              'राज्य, ज़िले और कस्बों के नाम: लोकल गवर्नमेंट डायरेक्टरी, भारत सरकार',
              'ریاست، ضلع اور قصبوں کے نام: لوکل گورنمنٹ ڈائریکٹری، حکومتِ ہند',
            ),
            () => openUrl('https://lgdirectory.gov.in/'),
            out: true,
          ),
          SectionTitle(s.legalAndPrivacy),
          row(
            Icons.gavel_outlined,
            s.termsAndConditions,
            () => LegalDocumentScreen.open(context, LegalDoc.terms),
          ),
          row(
            Icons.lock_outline,
            s.privacyPolicy,
            () => LegalDocumentScreen.open(context, LegalDoc.privacy),
          ),
          row(
            Icons.mail_outline,
            tr(
              'Grievance officer: Khurram Rashid',
              'शिकायत अधिकारी: Khurram Rashid',
              'شکایت افسر: Khurram Rashid',
            ),
            () => openUrl('mailto:ibtidaatech@gmail.com?subject=GaadiTime'),
            sub: 'ibtidaatech@gmail.com',
          ),
          FutureBuilder<String?>(
            future: _version,
            builder: (_, AsyncSnapshot<String?> v) => row(
              Icons.article_outlined,
              tr(
                'Open-source licences',
                'ओपन-सोर्स लाइसेंस',
                'اوپن سورس لائسنس',
              ),
              () => showLicensePage(
                context: context,
                applicationName: appInfo.name,
                applicationVersion: v.data ?? AppInfo.version,
              ),
              sub: s.appVersion(v.data ?? AppInfo.version),
            ),
          ),
        ],
      ),
    );
  }
}
