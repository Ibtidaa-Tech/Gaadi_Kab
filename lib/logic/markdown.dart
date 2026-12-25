/// A very small Markdown reader, just enough for the legal documents in
/// assets/legal/. Parsing is pure Dart so test/round4_test.dart can check it;
/// lib/widgets/markdown_view.dart turns the result into widgets.
///
/// Understood: `#`/`##`/`###` headings, paragraphs, `- ` bullets, `1. `
/// numbered items, `> ` quotes, pipe tables, `**bold**`, `[text](url)` and
/// `<url>`. Anything else is shown as plain text rather than dropped.
library;

sealed class MdBlock {
  const MdBlock();
}

class MdHeading extends MdBlock {
  const MdHeading(this.level, this.text);
  final int level; // 1, 2 or 3
  final String text;
}

class MdParagraph extends MdBlock {
  const MdParagraph(this.text);
  final String text;
}

class MdBullet extends MdBlock {
  const MdBullet(this.text);
  final String text;
}

class MdNumbered extends MdBlock {
  const MdNumbered(this.number, this.text);
  final int number;
  final String text;
}

class MdQuote extends MdBlock {
  const MdQuote(this.text);
  final String text;
}

class MdTable extends MdBlock {
  const MdTable(this.header, this.rows);
  final List<String> header;
  final List<List<String>> rows;
}

/// One run of text, bold or not.
class MdSpan {
  const MdSpan(this.text, {this.bold = false});
  final String text;
  final bool bold;

  @override
  bool operator ==(Object other) =>
      other is MdSpan && other.text == text && other.bold == bold;

  @override
  int get hashCode => Object.hash(text, bold);

  @override
  String toString() => bold ? '**$text**' : text;
}

final RegExp _heading = RegExp(r'^(#{1,3})\s+(.*)$');
final RegExp _bullet = RegExp(r'^[-*]\s+(.*)$');
final RegExp _numbered = RegExp(r'^(\d+)\.\s+(.*)$');
final RegExp _quote = RegExp(r'^>\s?(.*)$');
final RegExp _tableDivider = RegExp(r'^\|[\s:|-]+\|$');
final RegExp _link = RegExp(r'\[([^\]]*)\]\(([^)]*)\)');
final RegExp _autoLink = RegExp(r'<((?:https?|mailto):[^>]*)>');

List<String> _cells(String line) {
  var t = line.trim();
  if (t.startsWith('|')) t = t.substring(1);
  if (t.endsWith('|')) t = t.substring(0, t.length - 1);
  return t.split('|').map((c) => c.trim()).toList();
}

/// Turns a Markdown document into blocks, in order.
List<MdBlock> parseMarkdown(String source) {
  final lines = source.replaceAll('\r\n', '\n').split('\n');
  final blocks = <MdBlock>[];
  final paragraph = <String>[];

  void flush() {
    if (paragraph.isEmpty) return;
    blocks.add(MdParagraph(paragraph.join(' ').trim()));
    paragraph.clear();
  }

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trim();

    if (trimmed.isEmpty) {
      flush();
      continue;
    }

    // A table: a pipe row whose next line is the |---|---| divider.
    if (trimmed.startsWith('|') &&
        i + 1 < lines.length &&
        _tableDivider.hasMatch(lines[i + 1].trim())) {
      flush();
      final header = _cells(trimmed);
      final rows = <List<String>>[];
      var j = i + 2;
      while (j < lines.length && lines[j].trim().startsWith('|')) {
        rows.add(_cells(lines[j].trim()));
        j++;
      }
      blocks.add(MdTable(header, rows));
      i = j - 1;
      continue;
    }

    final heading = _heading.firstMatch(trimmed);
    if (heading != null) {
      flush();
      blocks.add(MdHeading(heading.group(1)!.length, heading.group(2)!.trim()));
      continue;
    }

    final quote = _quote.firstMatch(trimmed);
    if (quote != null) {
      flush();
      // Join wrapped quote lines into one block.
      final buffer = <String>[quote.group(1)!.trim()];
      var j = i + 1;
      while (j < lines.length && _quote.hasMatch(lines[j].trim())) {
        buffer.add(_quote.firstMatch(lines[j].trim())!.group(1)!.trim());
        j++;
      }
      blocks.add(MdQuote(buffer.join(' ').trim()));
      i = j - 1;
      continue;
    }

    // List items may wrap onto following indented lines.
    final bullet = _bullet.firstMatch(trimmed);
    final numbered = _numbered.firstMatch(trimmed);
    if (bullet != null || numbered != null) {
      flush();
      final buffer = <String>[
        bullet != null ? bullet.group(1)! : numbered!.group(2)!,
      ];
      var j = i + 1;
      while (j < lines.length) {
        final next = lines[j];
        final nextTrimmed = next.trim();
        final isContinuation =
            next.startsWith(' ') &&
            nextTrimmed.isNotEmpty &&
            !_bullet.hasMatch(nextTrimmed) &&
            !_numbered.hasMatch(nextTrimmed);
        if (!isContinuation) break;
        buffer.add(nextTrimmed);
        j++;
      }
      final text = buffer.join(' ').trim();
      blocks.add(
        bullet != null
            ? MdBullet(text)
            : MdNumbered(int.parse(numbered!.group(1)!), text),
      );
      i = j - 1;
      continue;
    }

    paragraph.add(trimmed);
  }
  flush();
  return blocks;
}

/// Splits one line into bold and plain runs, after flattening links.
/// `[text](url)` becomes "text (url)" unless the text already holds the url;
/// `<url>` becomes the bare url. Nothing here opens a browser - the app has
/// no browser dependency, so addresses are shown for reading and copying.
List<MdSpan> parseInline(String source) {
  var text = source.replaceAllMapped(_link, (m) {
    final label = m.group(1)!.trim();
    final url = m.group(2)!.trim();
    if (label.isEmpty) return url;
    if (label.contains(url) || url.contains(label)) return label;
    return '$label ($url)';
  });
  text = text.replaceAllMapped(_autoLink, (m) => m.group(1)!);

  final spans = <MdSpan>[];
  var rest = text;
  while (true) {
    final start = rest.indexOf('**');
    if (start < 0) break;
    final end = rest.indexOf('**', start + 2);
    if (end < 0) break;
    if (start > 0) spans.add(MdSpan(rest.substring(0, start)));
    final bold = rest.substring(start + 2, end);
    if (bold.isNotEmpty) spans.add(MdSpan(bold, bold: true));
    rest = rest.substring(end + 2);
  }
  if (rest.isNotEmpty) spans.add(MdSpan(rest));
  return spans.isEmpty ? const [MdSpan('')] : spans;
}
