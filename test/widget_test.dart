// Kept in the repo so `flutter create .` does not generate its default
// widget test (which refers to a MyApp class this project doesn't have).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaadi_kab/l10n/strings.dart';
import 'package:gaadi_kab/widgets/language_toggle.dart';

void main() {
  testWidgets('language toggle switches English <-> Hindi', (tester) async {
    appLang.value = AppLang.en;
    await tester.pumpWidget(
      LangScope(
        notifier: appLang,
        child: const MaterialApp(home: Scaffold(body: LanguageToggle())),
      ),
    );
    // In English, the button offers Hindi.
    expect(find.text('हिंदी'), findsOneWidget);

    await tester.tap(find.byType(LanguageToggle));
    await tester.pump();

    expect(appLang.value, AppLang.hi);
    expect(find.text('English'), findsOneWidget);
  });
}
