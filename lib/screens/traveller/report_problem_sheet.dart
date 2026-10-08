import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../models/complaint.dart';
import '../../models/trip.dart';
import '../../services/complaint_repository.dart';
import '../../ui/errors.dart';
import '../../widgets/sign_in_prompt.dart';

/// Reporting a listing: wrong timing, no such vehicle, somebody's phone
/// number in the notes, and so on.
///
/// Google Play requires an in-app way to report objectionable content in any
/// app where users post things, and the IT Rules 2021 require a grievance
/// route. The Terms give an email address as well, but an email is a worse
/// experience than a button, and asking somebody to write an email in English
/// is a barrier for most of the people this app is for.
class ReportProblemSheet extends StatefulWidget {
  const ReportProblemSheet({super.key, required this.trip});

  final Trip trip;

  /// Asks the person to sign in, then opens the sheet.
  /// Returns true if a report was filed.
  static Future<bool> open(BuildContext context, Trip trip) async {
    // Signed in, so the same person cannot file the same complaint a hundred
    // times, and so they can be answered.
    final user = await ensureSignedIn(context);
    if (user == null || !context.mounted) return false;
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReportProblemSheet(trip: trip),
    );
    return sent ?? false;
  }

  @override
  State<ReportProblemSheet> createState() => _ReportProblemSheetState();
}

class _ReportProblemSheetState extends State<ReportProblemSheet> {
  final _details = TextEditingController();
  ComplaintReason? _reason;
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = S.of(context);
    final reason = _reason;
    if (reason == null) {
      showSnack(context, s.errNeedReason);
      return;
    }
    final user = await ensureSignedIn(context);
    if (user == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final confirmed = await ComplaintRepository.instance.submit(
        ComplaintDraft(
          reason: reason,
          details: _details.text,
          trip: widget.trip,
        ),
        user.uid,
      );
      if (!mounted) return;
      showSnack(context, confirmed ? s.reportSent : s.savedOffline);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(s, e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        // Room for the keyboard when the details field has focus.
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.reportProblemTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                '${widget.trip.fromPlace} → ${widget.trip.toPlace}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(s.reportProblemIntro),
              const SizedBox(height: 16),
              Text(s.reportReasonLabel, style: theme.textTheme.titleSmall),
              // RadioGroup, not groupValue/onChanged on each tile: those are
              // deprecated as of Flutter 3.32.
              RadioGroup<ComplaintReason>(
                groupValue: _reason,
                onChanged: (r) => setState(() => _reason = r),
                child: Column(
                  children: [
                    for (final reason in ComplaintReason.values)
                      RadioListTile<ComplaintReason>(
                        value: reason,
                        title: Text(reason.label(s)),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _details,
                decoration: InputDecoration(
                  labelText: '${s.reportDetails} (${s.optional})',
                  hintText: s.reportDetailsHint,
                ),
                maxLength: 300,
                maxLines: 3,
                minLines: 2,
              ),
              const SizedBox(height: 8),
              Text(s.reportPromise, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.local_police_outlined,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.reportEmergency,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.flag_outlined),
                label: Text(s.reportSend),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
