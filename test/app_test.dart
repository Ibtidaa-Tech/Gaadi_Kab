// Opens the pages that need no internet, in all three languages.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaaditime/data/timetables.dart';
import 'package:gaaditime/kit/brand.dart';
import 'package:gaaditime/kit/store.dart';
import 'package:gaaditime/l10n/strings.dart';
import 'package:gaaditime/logic/markdown.dart';
import 'package:gaaditime/screens/city_screen.dart';
import 'package:gaaditime/screens/legal/legal_document_screen.dart';
import 'package:gaaditime/screens/safety_tab.dart';
import 'package:gaaditime/screens/trains_screen.dart';
import 'package:gaaditime/services/legal_service.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget frame(Widget page) => LangScope(
  notifier: appLang,
  child: MaterialApp(
    locale: Locale(appLang.value.name),
    supportedLocales: const <Locale>[Locale('en'), Locale('hi'), Locale('ur')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: buildTheme(appInfo, Brightness.light),
    home: page,
  ),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    appInfo = AppInfo(
      name: 'GaadiTime',
      slug: 'gaaditime',
      taglineOf: () => '',
      shareLineOf: () => '',
      accent: const Color(0xFF9BE03A),
      accentInk: const Color(0xFF3F7A0B),
    );
    await Store.init();
    await Timetables.instance.init();
  });

  for (final AppLang lang in AppLang.values) {
    testWidgets(
      'pages open in ${lang.name}, with large text on a small phone',
      (WidgetTester t) async {
        appLang.value = lang;
        t.view.physicalSize = const Size(360, 640);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        for (final Widget page in <Widget>[
          const Scaffold(body: SafetyTab()),
          const ShareTripScreen(route: 'Pupri', vehicle: 'BR06PA1234'),
          const TrainsScreen(),
          const CityScreen(),
        ]) {
          await t.pumpWidget(frame(page));
          await t.pump();
          expect(t.takeException(), isNull, reason: '$page');
        }
      },
    );

    test('the legal papers are complete in ${lang.name}', () async {
      for (final LegalDoc doc in LegalDoc.values) {
        final String text = await LegalService.instance.read(doc, lang);
        expect(text, contains('ibtidaatech@gmail.com'));
        expect(text, isNot(contains('FILL IN')));
        expect(
          parseMarkdown(text).whereType<MdHeading>().length,
          doc == LegalDoc.terms ? 13 : 14,
        );
      }
    });
  }

  testWidgets('a legal paper opens', (WidgetTester t) async {
    appLang.value = AppLang.en;
    await t.pumpWidget(frame(const LegalDocumentScreen(doc: LegalDoc.terms)));
    await t.pumpAndSettle();
    expect(find.text('Terms and Conditions'), findsWidgets);
  });
}
