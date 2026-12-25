// The common frame: splash + intro, header, left menu, right settings
// sidebar, date/time/weather strip and footer.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';
import 'brand.dart';
import 'dates.dart';
import 'store.dart';
import 'update_gate.dart';
import 'weather.dart';
import 'widgets.dart';

Future<void> openLink(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

/// Saved settings and the Figtree licence, before the first frame.
Future<void> initBrand(AppInfo info) async {
  appInfo = info;
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      <String>['Figtree font'],
      'Copyright The Figtree Project Authors. SIL Open Font License 1.1, https://openfontlicense.org',
    );
  });
  await Store.init();
  settings.load();
  weather.loadCache();
}

class BrandApp extends StatelessWidget {
  final AppInfo info;
  final WidgetBuilder home;
  const BrandApp({super.key, required this.info, required this.home});
  @override
  Widget build(BuildContext context) => LangScope(
    notifier: appLang,
    child: ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[settings, appLang]),
      builder: (BuildContext context, _) => MaterialApp(
        title: info.name,
        debugShowCheckedModeBanner: false,
        locale: Locale(appLang.value.name),
        supportedLocales: <Locale>[
          for (final AppLang l in AppLang.values) Locale(l.name),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: buildTheme(info, Brightness.light),
        darkTheme: buildTheme(info, Brightness.dark),
        themeMode: settings.theme,
        builder: (BuildContext context, Widget? child) {
          // Respect the phone's text size, plus the in-app size, up to a
          // limit where every screen still fits.
          final MediaQueryData q = MediaQuery.of(context);
          final double s = (q.textScaler.scale(16) / 16 * settings.textScale)
              .clamp(.9, 1.5);
          return MediaQuery(
            data: q.copyWith(
              textScaler: TextScaler.linear(s),
              alwaysUse24HourFormat: settings.use24h,
            ),
            child: UpdateGate(child: child!),
          );
        },
        home: Builder(builder: home),
      ),
    ),
  );
}

class NavItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const NavItem(this.icon, this.label, this.onTap);
}

class BrandShell extends StatelessWidget {
  final Widget body;
  final List<NavItem> menu;
  final List<Widget> actions;
  final List<Widget> extraSettings;
  final Widget? bottomNav;
  final String? title;
  final bool showFooter;
  const BrandShell({
    super.key,
    required this.body,
    required this.menu,
    this.actions = const <Widget>[],
    this.extraSettings = const <Widget>[],
    this.bottomNav,
    this.title,
    this.showFooter = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (BuildContext c) => IconButton(
            key: const Key('open-menu'),
            tooltip: tr('Menu', 'मेन्यू', 'مینو'),
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(c).openDrawer(),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Image.asset('assets/emblem_white.png', width: 26, height: 28),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                title ?? appInfo.name,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          ...actions,
          IconButton(
            key: const Key('toggle-dark'),
            tooltip: tr('Light or dark', 'हल्का या गहरा', 'ہلکا یا گہرا'),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () => settings.toggleDark(Theme.of(context).brightness),
          ),
          Builder(
            builder: (BuildContext c) => IconButton(
              key: const Key('open-settings'),
              tooltip: tr('Settings', 'सेटिंग', 'سیٹنگ'),
              icon: const Icon(Icons.tune),
              onPressed: () => Scaffold.of(c).openEndDrawer(),
            ),
          ),
        ],
      ),
      drawer: _Menu(menu),
      endDrawer: _SettingsBar(extraSettings),
      body: Column(
        children: <Widget>[
          const InfoStrip(),
          Expanded(child: body),
          if (showFooter && MediaQuery.viewInsetsOf(context).bottom == 0)
            const BrandFooter(),
        ],
      ),
      bottomNavigationBar: bottomNav == null
          ? null
          : MediaQuery.withNoTextScaling(child: bottomNav!),
    );
  }
}

/// Date, day, live time and weather, on the header colour.
class InfoStrip extends StatefulWidget {
  const InfoStrip({super.key});
  @override
  State<InfoStrip> createState() => _InfoStripState();
}

class _InfoStripState extends State<InfoStrip> with WidgetsBindingObserver {
  late Timer _t;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    unawaited(weather.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) unawaited(weather.refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime n = DateTime.now();
    const TextStyle s = TextStyle(
      color: Colors.white,
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
    );
    return Container(
      color: Brand.of(context).header,
      padding: const EdgeInsets.fromLTRB(16, 0, 10, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text.rich(
                TextSpan(
                  children: <InlineSpan>[
                    TextSpan(text: '${day3(n)}, ${fmtDate(n)}   '),
                    TextSpan(
                      text: keep(
                        fmtTime(n, h24: settings.use24h, seconds: true),
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: kTabular,
                      ),
                    ),
                  ],
                ),
                style: s,
                maxLines: 1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: weather,
            builder: (BuildContext context, _) {
              final WeatherNow? w = settings.weatherOn ? weather.now : null;
              final String text = w != null
                  ? w.temp
                  : !settings.weatherOn
                  ? tr('Weather', 'मौसम', 'موسم')
                  : weather.busy
                  ? tr('Updating', 'अपडेट हो रहा है', 'اپ ڈیٹ ہو رہا ہے')
                  : weather.problem ?? tr('Weather', 'मौसम', 'موسم');
              return InkWell(
                key: const Key('weather-chip'),
                borderRadius: BorderRadius.circular(6),
                onTap: () => _showWeather(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        w?.icon ?? Icons.wb_cloudy_outlined,
                        size: 18,
                        color: Brand.of(context).accent,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                          w != null && w.place.isNotEmpty
                              ? '$text ${w.place}'
                              : text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: s.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

void _showWeather(BuildContext context) {
  if (!settings.weatherOn) unawaited(weather.enable());
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => ListenableBuilder(
      listenable: weather,
      builder: (BuildContext context, _) {
        final WeatherNow? w = weather.now;
        final Brand b = Brand.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (w == null)
                  Text(
                    weather.busy
                        ? tr(
                            'Getting the weather for your area.',
                            'आपके इलाके का मौसम लाया जा रहा है।',
                            'آپ کے علاقے کا موسم لایا جا رہا ہے۔',
                          )
                        : '${weather.problem ?? tr('No weather yet', 'अभी मौसम नहीं मिला', 'ابھی موسم نہیں ملا')}. ${tr('Check that location and internet are on, then refresh.', 'लोकेशन और इंटरनेट चालू करके ताज़ा करें।', 'لوکیشن اور انٹرنیٹ چالو کر کے تازہ کریں۔')}',
                    style: const TextStyle(fontSize: 17),
                  )
                else ...<Widget>[
                  Row(
                    children: <Widget>[
                      Icon(w.icon, size: 52, color: b.accentText),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              w.temp,
                              style: const TextStyle(
                                fontSize: 34,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              w.place.isEmpty
                                  ? w.label
                                  : '${w.label}, ${keep(w.place)}',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  KeyValue(
                    tr('Wind', 'हवा', 'ہوا'),
                    '${(w.wind * 3.6).round()} km/h',
                  ),
                  KeyValue(
                    tr('Humidity', 'नमी', 'نمی'),
                    '${w.humidity.round()}%',
                  ),
                  KeyValue(
                    w.stale ? 'Last saved' : tr('Updated', 'अपडेट', 'اپ ڈیٹ'),
                    '${day3(w.at)} ${keep(fmtTime(w.at, h24: settings.use24h))}',
                  ),
                  if (weather.problem != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${weather.problem}. ${tr('Showing the last saved weather.', 'पिछला सेव किया मौसम दिख रहा है।', 'پچھلا محفوظ کیا موسم دکھ رہا ہے۔')}',
                        style: TextStyle(color: b.muted),
                      ),
                    ),
                ],
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: weather.busy
                      ? null
                      : () => weather.refresh(force: true, ask: true),
                  icon: const Icon(Icons.refresh),
                  label: Text(
                    weather.busy
                        ? tr('Updating', 'अपडेट हो रहा है', 'اپ ڈیٹ ہو رہا ہے')
                        : tr('Refresh', 'ताज़ा करें', 'تازہ کریں'),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tr(
                    'Based on data from MET Norway (CC BY 4.0). Place name by BigDataCloud.',
                    'MET Norway के डेटा पर आधारित (CC BY 4.0)। जगह का नाम BigDataCloud से।',
                    'MET Norway کے ڈیٹا پر مبنی (CC BY 4.0)۔ جگہ کا نام BigDataCloud سے۔',
                  ),
                  style: TextStyle(fontSize: 12, color: b.muted),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class BrandFooter extends StatelessWidget {
  const BrandFooter({super.key});
  @override
  Widget build(BuildContext context) {
    final Brand b = Brand.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: b.card,
      child: InkWell(
        onTap: () => openLink('https://ibtidaatech.com/'),
        child: Container(
          height: 34,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: b.line)),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Image.asset(
                'assets/emblem_${dark ? 'white' : 'navy'}.png',
                height: 17,
              ),
              const SizedBox(width: 8),
              Text(
                tr(
                  'Designed and developed by Ibtidaa Tech',
                  'डिज़ाइन और विकास: Ibtidaa Tech',
                  'ڈیزائن اور تیاری: Ibtidaa Tech',
                ),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: b.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  final List<NavItem> items;
  const _Menu(this.items);
  @override
  Widget build(BuildContext context) {
    Widget tile(IconData i, String t, VoidCallback f) => ListTile(
      leading: Icon(i),
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
      visualDensity: VisualDensity.compact,
      onTap: () {
        Navigator.pop(context);
        f();
      },
    );
    return Drawer(
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            color: Brand.of(context).header,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 20,
              20,
              18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Image.asset('assets/full_white.png', height: 46),
                const SizedBox(height: 16),
                Text(
                  appInfo.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  appInfo.tagline,
                  style: const TextStyle(
                    color: Color(0xFFC9DAEE),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: <Widget>[
                for (final NavItem n in items) tile(n.icon, n.label, n.onTap),
                const Divider(height: 17),
                tile(
                  Icons.share_outlined,
                  tr(
                    'Share ${appInfo.name}',
                    '${appInfo.name} शेयर करें',
                    '${appInfo.name} شیئر کریں',
                  ),
                  () => Share.share('${appInfo.shareLine}\n${appInfo.playUrl}'),
                ),
                tile(
                  Icons.star_outline,
                  tr(
                    'Rate on Play Store',
                    'Play Store पर रेटिंग दें',
                    'Play Store پر ریٹنگ دیں',
                  ),
                  () => openLink(appInfo.playUrl),
                ),
                tile(
                  Icons.mail_outline,
                  tr('Send feedback', 'सुझाव भेजें', 'رائے بھیجیں'),
                  () => openLink(
                    'mailto:ibtidaatech@gmail.com?subject=${appInfo.name}%20feedback',
                  ),
                ),
                tile(
                  Icons.info_outline,
                  tr('About', 'ऐप के बारे में', 'ایپ کے بارے میں'),
                  () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsBar extends StatelessWidget {
  final List<Widget> extra;
  const _SettingsBar(this.extra);

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: ListenableBuilder(
          listenable: settings,
          builder: (BuildContext context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: <Widget>[
              Text(
                tr('Settings', 'सेटिंग', 'سیٹنگ'),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SectionTitle('Language · भाषा · زبان'),
              Pick<AppLang>(
                value: appLang.value,
                options: kLangNames,
                onChanged: settings.setLang,
              ),
              SectionTitle(tr('Theme', 'थीम', 'تھیم')),
              Pick<ThemeMode>(
                value: settings.theme,
                options: <ThemeMode, String>{
                  ThemeMode.light: tr('Light', 'हल्का', 'ہلکا'),
                  ThemeMode.dark: tr('Dark', 'गहरा', 'گہرا'),
                  ThemeMode.system: tr('Phone', 'फ़ोन जैसा', 'فون جیسا'),
                },
                onChanged: (ThemeMode m) =>
                    settings.update((Settings s) => s.theme = m),
              ),
              SectionTitle(tr('Text size', 'अक्षर का आकार', 'حروف کا سائز')),
              Pick<int>(
                value: settings.textStep,
                options: <int, String>{
                  0: tr('Normal', 'सामान्य', 'عام'),
                  1: tr('Large', 'बड़ा', 'بڑا'),
                  2: tr('Larger', 'और बड़ा', 'اور بڑا'),
                },
                onChanged: (int m) =>
                    settings.update((Settings s) => s.textStep = m),
              ),
              ...extra,
              SectionTitle(
                tr('Date and weather', 'तारीख और मौसम', 'تاریخ اور موسم'),
              ),
              _sw(
                tr(
                  'Weather for my area',
                  'मेरे इलाके का मौसम',
                  'میرے علاقے کا موسم',
                ),
                settings.weatherOn,
                (bool v) {
                  if (v) {
                    unawaited(weather.enable());
                  } else {
                    settings.update((Settings s) => s.weatherOn = false);
                  }
                },
              ),
              _sw(
                tr('24-hour clock', '24 घंटे की घड़ी', '24 گھنٹے کی گھڑی'),
                settings.use24h,
                (bool v) => settings.update((Settings s) => s.use24h = v),
              ),
              _sw(
                tr('Temperature in °F', 'तापमान °F में', 'درجۂ حرارت °F میں'),
                settings.fahrenheit,
                (bool v) => settings.update((Settings s) => s.fahrenheit = v),
              ),
              SectionTitle(tr('Touch', 'टच', 'ٹچ')),
              _sw(
                tr('Vibrate on tap', 'छूने पर कंपन', 'چھونے پر تھرتھراہٹ'),
                settings.haptics,
                (bool v) => settings.update((Settings s) => s.haptics = v),
              ),
              SectionTitle(tr('Your data', 'आपका डेटा', 'آپ کا ڈیٹا')),
              Text(
                tr(
                  'Favourites and reminders are saved only on this phone. Back them up before you change phones.',
                  'पसंदीदा और रिमाइंडर सिर्फ़ इस फ़ोन में हैं। फ़ोन बदलने से पहले बैकअप लें।',
                  'پسندیدہ اور یاد دہانیاں صرف اس فون میں ہیں۔ فون بدلنے سے پہلے بیک اپ لیں۔',
                ),
                style: TextStyle(
                  color: Brand.of(context).muted,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Share.share(
                        Store.exportAll(appInfo.slug),
                        subject: '${appInfo.name} backup',
                      ),
                      child: Text(tr('Back up', 'बैकअप', 'بیک اپ')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _restore(context),
                      child: Text(tr('Restore', 'वापस लाएँ', 'واپس لائیں')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _sw(String t, bool v, ValueChanged<bool> f) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    title: Text(t, style: const TextStyle(fontSize: 15.5)),
    value: v,
    onChanged: f,
  );

  Future<void> _restore(BuildContext context) async {
    final TextEditingController c = TextEditingController();
    final String? text = await showDialog<String>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: Text(
          tr('Restore backup', 'बैकअप वापस लाएँ', 'بیک اپ واپس لائیں'),
        ),
        content: TextField(
          controller: c,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: tr(
              'Paste the backup text here',
              'बैकअप का टेक्स्ट यहाँ पेस्ट करें',
              'بیک اپ کا متن یہاں پیسٹ کریں',
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(tr('Cancel', 'रद्द करें', 'منسوخ کریں')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, c.text),
            child: Text(tr('Restore', 'वापस लाएँ', 'واپس لائیں')),
          ),
        ],
      ),
    );
    if (text == null || !context.mounted) return;
    final String? err = Store.importAll(appInfo.slug, text);
    if (err == null) {
      settings.load();
      onRestored?.call();
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ?? tr('Backup restored', 'बैकअप वापस आ गया', 'بیک اپ واپس آ گیا'),
        ),
      ),
    );
  }
}

/// Each app sets this to reload its own saved data after a restore.
VoidCallback? onRestored;

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Brand b = Brand.of(context);
    Widget link(IconData i, String t, String url) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(i),
      title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: Icon(Icons.north_east, size: 18, color: b.muted),
      onTap: () => openLink(url),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('About', 'ऐप के बारे में', 'ایپ کے بارے میں')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Image.asset(
              'assets/full_${dark ? 'white' : 'navy'}.png',
              height: 70,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '${appInfo.name} ${AppInfo.version}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${appInfo.tagline}. ${tr('Designed and developed by Ibtidaa Tech.', 'डिज़ाइन और विकास: Ibtidaa Tech।', 'ڈیزائن اور تیاری: Ibtidaa Tech۔')}',
            style: TextStyle(fontSize: 16, color: b.muted),
          ),
          const SectionTitle('Ibtidaa Tech'),
          link(
            Icons.language,
            tr('Website', 'वेबसाइट', 'ویب سائٹ'),
            'https://ibtidaatech.com/',
          ),
          link(
            Icons.smart_display_outlined,
            'YouTube',
            'https://www.youtube.com/@IbtidaaTech',
          ),
          link(
            Icons.photo_camera_outlined,
            'Instagram',
            'https://www.instagram.com/ibtidaatech/',
          ),
          link(
            Icons.work_outline,
            'LinkedIn',
            'https://www.linkedin.com/company/ibtidaatech/',
          ),
          link(
            Icons.campaign_outlined,
            tr('WhatsApp channel', 'WhatsApp चैनल', 'WhatsApp چینل'),
            'https://whatsapp.com/channel/0029Vb6R2Pq0wajovObeUw1d',
          ),
          link(
            Icons.mail_outline,
            'ibtidaatech@gmail.com',
            'mailto:ibtidaatech@gmail.com',
          ),
          SectionTitle(tr('Legal', 'कानूनी', 'قانونی')),
          link(
            Icons.shield_outlined,
            tr('Privacy policy', 'निजता नीति', 'رازداری کی پالیسی'),
            appInfo.privacyUrl,
          ),
          link(
            Icons.cloud_outlined,
            tr(
              'Weather data by MET Norway, CC BY 4.0',
              'मौसम का डेटा: MET Norway, CC BY 4.0',
              'موسم کا ڈیٹا: MET Norway, CC BY 4.0',
            ),
            'https://creativecommons.org/licenses/by/4.0/',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.article_outlined),
            title: Text(
              tr(
                'Open-source licences',
                'ओपन-सोर्स लाइसेंस',
                'اوپن سورس لائسنس',
              ),
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: () => showLicensePage(
              context: context,
              applicationName: appInfo.name,
              applicationVersion: AppInfo.version,
            ),
          ),
        ],
      ),
    );
  }
}
