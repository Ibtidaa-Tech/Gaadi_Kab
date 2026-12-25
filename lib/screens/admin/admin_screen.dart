import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../logic/clock.dart';
import '../../logic/schedule.dart';
import '../../models/complaint.dart';
import '../../models/trip_source.dart';
import '../../services/admin_actions.dart';
import '../../services/admin_service.dart';
import '../../services/complaint_repository.dart';
import '../../services/trip_repository.dart';
import '../../ui/errors.dart';
import '../trip_detail_screen.dart';
import '../../kit/widgets.dart';
import '../../models/fix.dart';
import '../../services/config_service.dart';
import '../../services/trust_repository.dart';
import '../common.dart';

/// The queue of reports, and what can be done about each one.
///
/// Reached from the About screen, and only shown there when `admins/{uid}`
/// exists for the signed-in account. The screen checks again itself, because
/// a menu item is not a permission — the real check is in firestore.rules,
/// which refuses the read to anybody else.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AdminScreen()));

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  // Held in state, not called inside build: a FutureBuilder given a fresh
  // Future on every rebuild starts again on every rebuild.
  late final Future<bool> _isAdmin = AdminService.instance.isAdmin();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.admin)),
      body: SafeArea(
        child: FutureBuilder<bool>(
          future: _isAdmin,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.data != true) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(s.adminNotAllowed),
                ),
              );
            }
            return const _Queue();
          },
        ),
      ),
    );
  }
}

class _Queue extends StatelessWidget {
  const _Queue();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const _DriverSwitch(),
        StreamBuilder<List<Fix>>(
          stream: TrustRepository.instance.watchOpen(),
          builder: (context, snap) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(
                '${tr('Corrections people sent', 'लोगों के भेजे सुधार', 'لوگوں کی بھیجی تصحیح')} (${snap.data?.length ?? 0})',
              ),
              if (snap.hasError)
                Note(friendlyError(s, snap.error!), warn: true),
              for (final f in snap.data ?? const <Fix>[]) _FixCard(fix: f),
            ],
          ),
        ),
        StreamBuilder<List<Complaint>>(
          stream: ComplaintRepository.instance.watchOpen(),
          builder: (context, snap) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle('${s.adminQueue} (${snap.data?.length ?? 0})'),
              if (snap.hasError)
                Note(friendlyError(s, snap.error!), warn: true),
              if (snap.data?.isEmpty ?? false) Note(s.adminNoReports),
              for (final c in snap.data ?? const <Complaint>[])
                _ComplaintCard(complaint: c),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lets drivers post their own vehicles. Leave it off until a lawyer has
/// confirmed that this needs no aggregator licence.
class _DriverSwitch extends StatelessWidget {
  const _DriverSwitch();

  Future<void> _set(BuildContext context, bool on) async {
    final s = S.of(context);
    if (on) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(
            tr(
              'Let drivers join?',
              'ड्राइवरों को शामिल करें?',
              'ڈرائیوروں کو شامل کریں؟',
            ),
          ),
          content: Text(
            tr(
              'Drivers will be able to register and post their own vehicles. The Motor Vehicle Aggregator Guidelines, 2025 may then apply to you. Turn this on only after a lawyer has said it is fine.',
              'ड्राइवर रजिस्टर करके अपनी गाड़ियाँ डाल सकेंगे। तब मोटर वाहन एग्रीगेटर दिशानिर्देश, 2025 आप पर लागू हो सकते हैं। वकील की सलाह के बाद ही चालू करें।',
              'ڈرائیور رجسٹر کر کے اپنی گاڑیاں ڈال سکیں گے۔ تب موٹر وہیکل ایگریگیٹر گائیڈلائنز، 2025 آپ پر لاگو ہو سکتی ہیں۔ وکیل کے مشورے کے بعد ہی چالو کریں۔',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(tr('Turn on', 'चालू करें', 'چالو کریں')),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    try {
      await ConfigService.instance.setDrivers(on);
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(s, e));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: ConfigService.instance.driversOn,
    builder: (context, on, _) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        tr(
          'Drivers can post their own vehicles',
          'ड्राइवर अपनी गाड़ियाँ डाल सकते हैं',
          'ڈرائیور اپنی گاڑیاں ڈال سکتے ہیں',
        ),
      ),
      subtitle: Text(
        on
            ? tr('On for everyone', 'सबके लिए चालू', 'سب کے لیے چالو')
            : tr(
                'Off. The app is a timetable only.',
                'बंद। ऐप सिर्फ़ टाइमटेबल है।',
                'بند۔ ایپ صرف ٹائم ٹیبل ہے۔',
              ),
      ),
      value: on,
      onChanged: (v) => _set(context, v),
    ),
  );
}

class _FixCard extends StatelessWidget {
  const _FixCard({required this.fix});

  final Fix fix;

  Future<void> _open(BuildContext context) async {
    final trip = await TripRepository.instance.getOne(fix.tripId);
    if (!context.mounted) return;
    if (trip == null) {
      showSnack(context, S.of(context).adminListingGone);
      return;
    }
    push(context, TripDetailScreen(trip: trip));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(fix.route, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${fix.kind.label}: ${fix.text}'),
          Row(
            children: [
              TextButton(
                onPressed: () => _open(context),
                child: Text(S.of(context).adminOpenListing),
              ),
              TextButton(
                onPressed: () => TrustRepository.instance.settle(fix),
                child: Text(S.of(context).adminMarkDone),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _ComplaintCard extends StatefulWidget {
  const _ComplaintCard({required this.complaint});

  final Complaint complaint;

  @override
  State<_ComplaintCard> createState() => _ComplaintCardState();
}

class _ComplaintCardState extends State<_ComplaintCard> {
  bool _busy = false;

  Complaint get c => widget.complaint;

  /// Runs one admin action, with the spinner and the error handling that
  /// every one of them needs.
  Future<void> _run(Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final s = S.of(context);
    try {
      final message = await action();
      if (!mounted) return;
      showSnack(context, message);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String message, String yesLabel) async {
    final s = S.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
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
            child: Text(yesLabel),
          ),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _openListing() async {
    final s = S.of(context);
    setState(() => _busy = true);
    try {
      final trip = await TripRepository.instance.getOne(c.tripId);
      if (!mounted) return;
      if (trip == null) {
        showSnack(context, s.adminListingGone);
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => TripDetailScreen(trip: trip)),
      );
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.reason.label(s),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (c.at != null)
                  Text(
                    displayDate(isoDate(c.at!)),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(c.route, style: theme.textTheme.bodyMedium),
            if (c.details.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('“${c.details}”', style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Chip(
                  label: Text(
                    c.source == TripSource.driver
                        ? s.adminDriverPosted
                        : s.unverified,
                  ),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: c.source == TripSource.driver
                      ? null
                      : theme.colorScheme.errorContainer,
                ),
                // A complaint about somebody's private information has to be
                // dealt with fastest, so it is called out.
                if (c.reason == ComplaintReason.personalInfo)
                  Chip(
                    avatar: Icon(
                      Icons.priority_high,
                      size: 16,
                      color: theme.colorScheme.onError,
                    ),
                    label: Text(s.reasonPersonalInfo),
                    backgroundColor: theme.colorScheme.error,
                    labelStyle: TextStyle(color: theme.colorScheme.onError),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(),
              )
            else
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: _openListing,
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(s.adminOpenListing),
                  ),
                  TextButton.icon(
                    onPressed: () => _run(() async {
                      await TripRepository.instance.setActive(c.tripId, false);
                      return s.adminListingHidden;
                    }),
                    icon: const Icon(Icons.visibility_off_outlined, size: 18),
                    label: Text(s.adminHideListing),
                  ),
                  TextButton.icon(
                    onPressed: () => _run(() async {
                      await TripRepository.instance.setActive(c.tripId, true);
                      return s.adminListingShown;
                    }),
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: Text(s.adminShowListing),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      if (!await _confirm(
                        s.adminDeleteConfirm,
                        s.deleteForever,
                      )) {
                        return;
                      }
                      await _run(() async {
                        await TripRepository.instance.delete(c.tripId);
                        return s.adminListingDeleted;
                      });
                    },
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(s.adminDeleteListing),
                  ),
                  if (c.driverId.isNotEmpty)
                    TextButton.icon(
                      onPressed: () async {
                        if (!await _confirm(
                          s.adminBlockConfirm,
                          s.adminBlockDriver,
                        )) {
                          return;
                        }
                        await _run(() async {
                          final hidden = await AdminActions.instance
                              .blockDriver(c.driverId);
                          return s.adminBlocked(hidden);
                        });
                      },
                      icon: const Icon(Icons.block, size: 18),
                      label: Text(s.adminBlockDriver),
                    ),
                  if (c.driverId.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => _run(() async {
                        await AdminActions.instance.unblockDriver(c.driverId);
                        return s.adminUnblocked;
                      }),
                      icon: const Icon(Icons.lock_open, size: 18),
                      label: Text(s.adminUnblockDriver),
                    ),
                  // Last, because it takes the card off the queue.
                  TextButton.icon(
                    onPressed: () => _run(() async {
                      await ComplaintRepository.instance.setStatus(
                        c.id,
                        ComplaintStatus.done,
                      );
                      return s.adminMarkedDone;
                    }),
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(s.adminMarkDone),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
