import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../../logic/markdown.dart';
import '../../services/legal_service.dart';
import '../../widgets/language_toggle.dart';
import '../../widgets/markdown_view.dart';

/// Shows one legal document, in the language the app is currently set to.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({super.key, required this.doc});

  final LegalDoc doc;

  static Future<void> open(BuildContext context, LegalDoc doc) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => LegalDocumentScreen(doc: doc)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final title = doc == LegalDoc.privacy ? s.privacyPolicy : s.termsAndConditions;
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: const [LanguageToggle()]),
      body: SafeArea(
        child: FutureBuilder<String>(
          // Rebuilt when the language changes, because S.of watches it.
          future: LegalService.instance.read(doc, s.lang),
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text(s.legalLoadFailed));
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return Scrollbar(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: MarkdownView(blocks: parseMarkdown(snap.data!)),
              ),
            );
          },
        ),
      ),
    );
  }
}
