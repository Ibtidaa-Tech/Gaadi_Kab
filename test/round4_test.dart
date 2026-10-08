import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/l10n/strings.dart';
import 'package:gaadi_kab/logic/markdown.dart';
import 'package:gaadi_kab/screens/legal/consent_gate.dart';
import 'package:gaadi_kab/services/legal_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  group('markdown blocks', () {
    test('headings at three levels', () {
      final b = parseMarkdown('# One\n\n## Two\n\n### Three\n');
      expect(b.length, 3);
      expect((b[0] as MdHeading).level, 1);
      expect((b[0] as MdHeading).text, 'One');
      expect((b[2] as MdHeading).level, 3);
    });

    test('wrapped lines join into one paragraph', () {
      final b = parseMarkdown('This sentence\nwraps over\nthree lines.\n');
      expect(b.length, 1);
      expect((b.single as MdParagraph).text, 'This sentence wraps over three lines.');
    });

    test('a blank line starts a new paragraph', () {
      final b = parseMarkdown('First.\n\nSecond.\n');
      expect(b.whereType<MdParagraph>().length, 2);
    });

    test('bullets and numbered items, including wrapped ones', () {
      final b = parseMarkdown('- one\n- two that\n  wraps\n\n1. first\n2. second\n');
      final bullets = b.whereType<MdBullet>().toList();
      final numbers = b.whereType<MdNumbered>().toList();
      expect(bullets.map((x) => x.text).toList(), ['one', 'two that wraps']);
      expect(numbers.map((x) => x.number).toList(), [1, 2]);
      expect(numbers.last.text, 'second');
    });

    test('quote lines join into one block', () {
      final b = parseMarkdown('> a note\n> over two lines\n');
      expect((b.single as MdQuote).text, 'a note over two lines');
    });

    test('table header and rows', () {
      final b = parseMarkdown('| A | B |\n| --- | --- |\n| 1 | 2 |\n| 3 | 4 |\n');
      final t = b.single as MdTable;
      expect(t.header, ['A', 'B']);
      expect(t.rows, [
        ['1', '2'],
        ['3', '4'],
      ]);
    });

    test('a pipe line without a divider stays plain text', () {
      final b = parseMarkdown('| not | a table |\n');
      expect(b.single, isA<MdParagraph>());
    });

    test('nothing is dropped', () {
      final b = parseMarkdown('# H\n\npara\n\n- item\n\n> quote\n');
      expect(b.length, 4);
    });
  });

  group('markdown inline', () {
    test('bold runs', () {
      expect(parseInline('a **b** c'), const [
        MdSpan('a '),
        MdSpan('b', bold: true),
        MdSpan(' c'),
      ]);
    });

    test('an unclosed marker is left alone', () {
      expect(parseInline('a ** b'), const [MdSpan('a ** b')]);
    });

    test('links become readable text', () {
      expect(parseInline('see [the page](https://x.test)').last.text,
          contains('the page (https://x.test)'));
      expect(parseInline('<https://x.test>'), const [MdSpan('https://x.test')]);
      expect(parseInline('[https://x.test](https://x.test)'),
          const [MdSpan('https://x.test')]);
    });

    test('empty input gives one empty span', () {
      expect(parseInline(''), const [MdSpan('')]);
    });
  });

  group('consent gate', () {
    setUp(() {
      // A fresh, empty preference store for each test, so nothing has been
      // accepted yet.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      appLang.value = AppLang.en;
    });

    Future<void> pumpGate(WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: ConsentGate(child: Text('THE APP'))),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the app is hidden until the documents are accepted', (
      tester,
    ) async {
      await pumpGate(tester);
      expect(find.text('THE APP'), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('Continue does nothing until the box is ticked', (
      tester,
    ) async {
      await pumpGate(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('THE APP'), findsNothing);
    });

    // This is the bug from 30 Sep 2026: ticking the box and tapping Continue
    // did nothing, because setState was given an arrow body that returned
    // the Future it assigned.
    testWidgets('ticking the box and tapping Continue opens the app', (
      tester,
    ) async {
      await pumpGate(tester);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();
      expect(find.text('THE APP'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
    });

    testWidgets('an accepted version is remembered, so the gate stays open', (
      tester,
    ) async {
      await pumpGate(tester);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
      await tester.pumpAndSettle();

      // Same stored preferences, a brand new widget tree: as if reopened.
      await tester.pumpWidget(const SizedBox());
      await pumpGate(tester);
      expect(find.text('THE APP'), findsOneWidget);
    });

    testWidgets('someone who already accepted never sees the screen', (
      tester,
    ) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(<String, Object>{
            'acceptedLegalVersion': kLegalVersion,
          });
      await pumpGate(tester);
      expect(find.text('THE APP'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
    });
  });

  group('bundled legal documents', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('asset paths follow the version number', () {
      expect(
        LegalService.instance.assetPath(LegalDoc.privacy, AppLang.en),
        'assets/legal/privacy-v$kLegalVersion-en.md',
      );
      expect(
        LegalService.instance.assetPath(LegalDoc.terms, AppLang.hi),
        'assets/legal/terms-v$kLegalVersion-hi.md',
      );
    });

    test('all four documents load and parse', () async {
      for (final doc in LegalDoc.values) {
        for (final lang in AppLang.values) {
          final path = LegalService.instance.assetPath(doc, lang);
          final text = await rootBundle.loadString(path);
          expect(text.length, greaterThan(3000), reason: '$path is too short');
          final blocks = parseMarkdown(text);
          expect(blocks.length, greaterThan(50), reason: '$path parsed thin');
          expect(blocks.first, isA<MdHeading>(), reason: '$path lacks a title');
        }
      }
    });

    // Line wrapping and **bold** must not make these checks fail, so the
    // documents are flattened before searching.
    String flatten(String s) =>
        s.replaceAll('**', '').replaceAll(RegExp(r'\s+'), ' ');

    test('the clauses the law requires are still present', () async {
      final privacy = flatten(
        await rootBundle.loadString(
          LegalService.instance.assetPath(LegalDoc.privacy, AppLang.en),
        ),
      );
      for (final phrase in const [
        'Digital Personal Data Protection Act, 2023',
        'Grievance Officer',
        '24 hours',
        '15 days',
        'Delete my account',
        'ibtidaatech@gmail.com',
        'Data Protection Board of India',
        '18 years old to create an account',
      ]) {
        expect(privacy, contains(phrase), reason: 'privacy policy lost: $phrase');
      }

      final terms = flatten(
        await rootBundle.loadString(
          LegalService.instance.assetPath(LegalDoc.terms, AppLang.en),
        ),
      );
      for (final phrase in const [
        'not liable for any loss arising from Content posted by users',
        'death or personal injury caused by our own negligence',
        'Consumer Protection Act, 2019',
        'courts at Patna, Bihar, India have exclusive jurisdiction',
        'We are an intermediary',
        'No contract of carriage is created through the App',
        'Motor Vehicles Act, 1988',
        'We do not verify any of it',
      ]) {
        expect(terms, contains(phrase), reason: 'terms lost: $phrase');
      }
    });

    test('both languages cover the same numbered sections', () async {
      for (final doc in LegalDoc.values) {
        final en = parseMarkdown(
          await rootBundle.loadString(
            LegalService.instance.assetPath(doc, AppLang.en),
          ),
        ).whereType<MdHeading>().where((h) => h.level == 2).length;
        final hi = parseMarkdown(
          await rootBundle.loadString(
            LegalService.instance.assetPath(doc, AppLang.hi),
          ),
        ).whereType<MdHeading>().where((h) => h.level == 2).length;
        expect(hi, en, reason: '$doc: Hindi has $hi sections, English has $en');
      }
    });
  });
}
