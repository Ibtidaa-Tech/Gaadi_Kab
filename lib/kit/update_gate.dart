// Asks the Play Store for updates, reminds for seven days, then locks.
//
// With no internet, or when the app did not come from the Play Store, the
// check fails and the app simply opens. Alarms belong to Android, so they
// keep ringing whatever this shows.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import 'brand.dart';
import 'shell.dart';
import 'store.dart';
import 'update_rule.dart';

/// Try the screens on a test build:
/// flutter run --dart-define=UPDATE_DEMO=remind   (or lock)
const String _demo = String.fromEnvironment('UPDATE_DEMO');

class UpdateGate extends StatefulWidget {
  final Widget child;
  const UpdateGate({super.key, required this.child});
  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  static const Duration _again = Duration(hours: 6);
  static const String _key = 'cache.update'; // not part of a backup
  static final MethodChannel _c = MethodChannel(
    'com.ibtidaatech.${appInfo.slug}/update',
  );

  UpdateStep _step = UpdateStep.none;
  int _left = kUpdateGraceDays;
  DateTime? _checked;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) return;
    final DateTime? c = _checked;
    // Look again at once if a notice is showing: the update may be done.
    if (_step != UpdateStep.none ||
        c == null ||
        DateTime.now().difference(c).abs() > _again) {
      unawaited(_check());
    }
  }

  void _show(UpdateStep s, [int left = 0]) {
    if (!mounted) return;
    if (s != UpdateStep.none) FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = s;
      _left = left;
    });
  }

  Future<void> _check() async {
    if (_busy) return;
    if (!kReleaseMode && _demo.isNotEmpty) {
      if (_checked == null) {
        _show(_demo == 'lock' ? UpdateStep.lock : UpdateStep.remind, 5);
      }
      _checked = DateTime.now();
      return;
    }
    if (kIsWeb || !settings.introDone) return;
    Map<String, dynamic>? r;
    try {
      r = await _c.invokeMapMethod<String, dynamic>('check');
    } catch (_) {
      // Offline, or not installed from the Play Store.
    }
    if (!mounted) return;
    if (r == null) {
      _checked = null; // try again next time the app is opened
      _show(UpdateStep.none);
      return;
    }
    _checked = DateTime.now();
    if (r['available'] != true) {
      Store.remove(_key);
      _show(UpdateStep.none);
      return;
    }
    final ({int daysLeft, UpdateMemory memory, UpdateStep step}) u = updateStep(
      UpdateMemory.from(Store.json(_key, null)),
      installed: r['installed'] is int ? r['installed'] as int : 0,
      now: DateTime.now(),
    );
    Store.putJson(_key, u.memory.toJson());
    // A reminder already on screen stays until it is answered.
    if (u.step == UpdateStep.none && _step == UpdateStep.remind) return;
    _show(u.step, u.daysLeft);
    if (r['started'] == true) await _update(); // finish one that was cut short
  }

  void _later() {
    final UpdateMemory? m = UpdateMemory.from(Store.json(_key, null));
    if (m != null) {
      Store.putJson(
        _key,
        UpdateMemory(m.installed, m.firstSeen, DateTime.now()).toJson(),
      );
    }
    _show(UpdateStep.none);
  }

  Future<void> _update() async {
    if (_busy) return;
    setState(() => _busy = true);
    String? r;
    try {
      r = await _c.invokeMethod<String>('start');
    } catch (_) {}
    if (!mounted) return;
    setState(() => _busy = false);
    // Google's own screen could not open, so use the store page instead.
    if (r != 'ok' && r != 'cancelled') await openLink(appInfo.playUrl);
  }

  @override
  Widget build(BuildContext context) {
    final bool on = _step != UpdateStep.none;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ExcludeFocus(
          excluding: on,
          child: ExcludeSemantics(
            excluding: on,
            child: IgnorePointer(ignoring: on, child: widget.child),
          ),
        ),
        if (on)
          UpdateNotice(
            locked: _step == UpdateStep.lock,
            daysLeft: _left,
            busy: _busy,
            onUpdate: _update,
            onLater: _later,
          ),
      ],
    );
  }
}

class UpdateNotice extends StatelessWidget {
  final bool locked, busy;
  final int daysLeft;
  final VoidCallback onUpdate, onLater;
  const UpdateNotice({
    super.key,
    required this.locked,
    required this.daysLeft,
    required this.busy,
    required this.onUpdate,
    required this.onLater,
  });

  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final String app = appInfo.name;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 56),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Image.asset(
                      'assets/app.png',
                      width: 84,
                      height: 84,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    locked
                        ? tr(
                            'Update $app to continue',
                            'आगे बढ़ने के लिए $app अपडेट करें',
                            'آگے بڑھنے کے لیے $app اپ ڈیٹ کریں',
                          )
                        : tr(
                            'A new version of $app is ready',
                            '$app का नया संस्करण तैयार है',
                            '$app کا نیا ورژن تیار ہے',
                          ),
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    locked
                        ? tr(
                            'This version is out of date. Your saved work is safe and will be here after the update.',
                            'यह संस्करण पुराना हो गया है। आपका सेव किया हुआ सब कुछ सुरक्षित है और अपडेट के बाद भी यहीं रहेगा।',
                            'یہ ورژن پرانا ہو گیا ہے۔ آپ کا محفوظ کیا ہوا سب کچھ سلامت ہے اور اپ ڈیٹ کے بعد بھی یہیں رہے گا۔',
                          )
                        : tr(
                            'You can keep using this version for $daysLeft more ${daysLeft == 1 ? 'day' : 'days'}. After that you will need to update.',
                            'यह संस्करण $daysLeft दिन और चलेगा। उसके बाद अपडेट करना ज़रूरी होगा।',
                            'یہ ورژن $daysLeft دن اور چلے گا۔ اس کے بعد اپ ڈیٹ کرنا ضروری ہوگا۔',
                          ),
                    style: TextStyle(fontSize: 17, height: 1.4, color: b.muted),
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    key: const Key('update-now'),
                    onPressed: busy ? null : onUpdate,
                    child: Text(
                      busy
                          ? 'Opening Google Play'
                          : tr(
                              'Update now',
                              'अभी अपडेट करें',
                              'ابھی اپ ڈیٹ کریں',
                            ),
                    ),
                  ),
                  if (!locked) ...<Widget>[
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('update-later'),
                      onPressed: busy ? null : onLater,
                      child: Text(tr('Later', 'बाद में', 'بعد میں')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
