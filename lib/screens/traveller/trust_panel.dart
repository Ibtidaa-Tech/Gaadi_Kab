import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../kit/brand.dart';
import '../../kit/dates.dart';
import '../../kit/store.dart';
import '../../kit/widgets.dart';
import '../../l10n/strings.dart';
import '../../logic/trust.dart';
import '../../models/fix.dart';
import '../../models/trip.dart';
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import '../../services/trip_repository.dart';
import '../../services/trust_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/sign_in_prompt.dart';
import '../../widgets/trip_card.dart';
import '../common.dart';
import 'add_route_screen.dart';

/// How reliable a timing is, and the two buttons that make it better.
class TrustPanel extends StatefulWidget {
  const TrustPanel({super.key, required this.trip, required this.mine});
  final Trip trip;
  final bool mine;
  @override
  State<TrustPanel> createState() => _TrustPanelState();
}

class _TrustPanelState extends State<TrustPanel> {
  bool? _said;
  String? _uid;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _uid = AuthService.instance.currentUser?.uid;
    _look();
  }

  Future<void> _look() async {
    final String? u = _uid;
    if (u == null || widget.mine) return;
    try {
      final bool? v = await TrustRepository.instance
          .watchMine(widget.trip.id, u)
          .first;
      if (mounted) setState(() => _said = v);
    } catch (_) {
      // Only means the buttons do not show an earlier answer.
    }
  }

  Future<void> _say(bool ok) async {
    final S s = S.of(context);
    final User? u = await ensureSignedIn(context);
    if (u == null || !mounted) return;
    setState(() => _busy = true);
    try {
      if (_uid != u.uid) {
        _uid = u.uid;
        await _look();
      }
      final bool sent = await TrustRepository.instance.say(
        widget.trip.id,
        u.uid,
        before: _said,
        ok: ok,
      );
      if (!mounted) return;
      tick();
      setState(() => _said = ok);
      toast(
        context,
        sent
            ? tr(
                'Thank you. That helps the next person.',
                'धन्यवाद। इससे अगले यात्री की मदद होगी।',
                'شکریہ۔ اس سے اگلے مسافر کی مدد ہوگی۔',
              )
            : s.savedOffline,
      );
      if (!ok) await suggestFix(context, widget.trip);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Trip t = widget.trip;
    final (String word, IconData icon, Color color) = trustLook(context, t);
    final int? percent = reliability(t);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    word,
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                if (percent != null)
                  Text(
                    '$percent%',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Note(
              t.lastOkAt != null
                  ? <String>[
                      tr(
                        'Last confirmed on ${fmtDate(t.lastOkAt!)}.',
                        'पिछली पुष्टि ${fmtDate(t.lastOkAt!)} को।',
                        'پچھلی تصدیق ${fmtDate(t.lastOkAt!)} کو۔',
                      ),
                      if (t.wrongCount > 0)
                        tr(
                          '${t.wrongCount} said it is wrong.',
                          '${t.wrongCount} ने गलत बताया।',
                          '${t.wrongCount} نے غلط بتایا۔',
                        ),
                    ].join(' ')
                  : t.wrongCount > 0
                  ? tr(
                      '${t.wrongCount} said it is wrong.',
                      '${t.wrongCount} ने गलत बताया।',
                      '${t.wrongCount} نے غلط بتایا۔',
                    )
                  : S.of(context).unverifiedExplain,
            ),
            if (widget.mine)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Note(
                  tr(
                    'You added this, so others have to confirm it.',
                    'इसे आपने जोड़ा है, इसलिए पुष्टि दूसरे लोग करेंगे।',
                    'اسے آپ نے جوڑا ہے، اس لیے تصدیق دوسرے لوگ کریں گے۔',
                  ),
                ),
              )
            else ...<Widget>[
              const SizedBox(height: 14),
              Text(
                tr('Is this right?', 'क्या यह सही है?', 'کیا یہ صحیح ہے؟'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _button(
                      true,
                      Icons.thumb_up_outlined,
                      tr('Yes, right', 'हाँ, सही है', 'ہاں، صحیح ہے'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _button(
                      false,
                      Icons.thumb_down_outlined,
                      tr('No, wrong', 'नहीं, गलत है', 'نہیں، غلط ہے'),
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: () => suggestFix(context, t),
                icon: const Icon(Icons.edit_note),
                label: Text(
                  tr('Suggest a correction', 'सुधार बताएँ', 'تصحیح بتائیں'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _button(bool ok, IconData icon, String label) {
    final bool on = _said == ok;
    return OutlinedButton.icon(
      key: Key(ok ? 'say-right' : 'say-wrong'),
      style: on
          ? OutlinedButton.styleFrom(backgroundColor: Brand.of(context).soft)
          : null,
      onPressed: _busy ? null : () => _say(ok),
      icon: Icon(on ? Icons.check : icon, size: 20),
      label: Text(label),
    );
  }
}

/// Asks what should be corrected and sends it to whoever added the route.
Future<void> suggestFix(BuildContext context, Trip trip) async {
  final S s = S.of(context);
  FixKind kind = FixKind.time;
  final TextEditingController text = TextEditingController();
  final bool? send = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (BuildContext context) => StatefulBuilder(
      builder: (BuildContext context, StateSetter set) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              tr(
                'What should change?',
                'क्या बदलना चाहिए?',
                'کیا بدلنا چاہیے؟',
              ),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final FixKind k in FixKind.values)
                  FilterChip(
                    label: Text(k.label),
                    selected: kind == k,
                    onSelected: (_) => set(() => kind = k),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: text,
              maxLength: 300,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr(
                  'The correct detail',
                  'सही जानकारी',
                  'صحیح معلومات',
                ),
                hintText: tr(
                  'e.g. it leaves at 8:00 AM now',
                  'जैसे अब सुबह 8 बजे निकलती है',
                  'جیسے اب صبح 8 بجے نکلتی ہے',
                ),
              ),
              onChanged: (_) => set(() {}),
            ),
            Note(
              tr(
                'The person who added this route and our team can read this.',
                'इसे रूट जोड़ने वाला और हमारी टीम पढ़ सकती है।',
                'اسے روٹ جوڑنے والا اور ہماری ٹیم پڑھ سکتی ہے۔',
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: text.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: Text(tr('Send', 'भेजें', 'بھیجیں')),
            ),
          ],
        ),
      ),
    ),
  );
  if (send != true || !context.mounted) return;
  final User? u = await ensureSignedIn(context);
  if (u == null || !context.mounted) return;
  try {
    final bool sent = await TrustRepository.instance.suggest(
      trip,
      u.uid,
      kind,
      text.text,
    );
    if (context.mounted)
      showSnack(
        context,
        sent
            ? tr(
                'Correction sent. Thank you!',
                'सुधार भेज दिया। धन्यवाद!',
                'تصحیح بھیج دی۔ شکریہ!',
              )
            : s.savedOffline,
      );
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(s, e));
  }
}

/// For the person who added a route, and for admins: corrections people sent,
/// change it, remove it.
class RouteOwnerTools extends StatefulWidget {
  const RouteOwnerTools({super.key, required this.trip});
  final Trip trip;
  @override
  State<RouteOwnerTools> createState() => _RouteOwnerToolsState();
}

class _RouteOwnerToolsState extends State<RouteOwnerTools> {
  bool _admin = false, _busy = false;
  Stream<List<Fix>>? _fixes;

  bool get _mine =>
      AuthService.instance.currentUser?.uid == widget.trip.driverId;

  @override
  void initState() {
    super.initState();
    if (_mine) _fixes = TrustRepository.instance.watchFor(widget.trip.id);
    AdminService.instance.isAdmin().then((bool a) {
      if (!mounted || !a) return;
      setState(() {
        _admin = true;
        _fixes ??= TrustRepository.instance.watchFor(widget.trip.id);
      });
    });
  }

  Future<void> _delete() async {
    final S s = S.of(context);
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: Text(s.deleteRoute),
        content: Text(s.deleteRouteConfirm),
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
    try {
      await TripRepository.instance.delete(widget.trip.id);
      if (!mounted) return;
      showSnack(context, s.routeDeleted);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final S s = S.of(context);
    if (widget.trip.isVerified || (!_mine && !_admin))
      return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionTitle(_mine ? s.youAddedThis : s.admin),
        StreamBuilder<List<Fix>>(
          stream: _fixes,
          builder: (BuildContext context, AsyncSnapshot<List<Fix>> snap) =>
              Column(
                children: <Widget>[
                  for (final Fix f in snap.data ?? const <Fix>[])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    f.kind.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(f.text),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () =>
                                  TrustRepository.instance.settle(f),
                              child: Text(tr('Done', 'हो गया', 'ہو گیا')),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
        ),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => AddRouteScreen.edit(context, widget.trip),
                icon: const Icon(Icons.edit_outlined),
                label: Text(s.edit),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_outline),
                label: Text(tr('Delete', 'हटाएँ', 'ہٹائیں')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
