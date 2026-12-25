import 'package:flutter/material.dart';

import '../logic/markdown.dart';

/// Renders the blocks from [parseMarkdown]. Used for the legal documents.
class MarkdownView extends StatelessWidget {
  const MarkdownView({super.key, required this.blocks});

  final List<MdBlock> blocks;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final block in blocks) _block(context, block)],
    );
  }

  // A switch expression over the sealed MdBlock type, so adding a new block
  // kind is a compile error here rather than a silently missing paragraph.
  Widget _block(BuildContext context, MdBlock block) => switch (block) {
    MdHeading(:final level, :final text) => _heading(context, level, text),
    MdParagraph(:final text) => _paragraph(context, text),
    MdQuote(:final text) => _quote(context, text),
    MdBullet(:final text) => _listItem(context, '•', text),
    MdNumbered(:final number, :final text) => _listItem(
      context,
      '$number.',
      text,
    ),
    MdTable(:final header, :final rows) => _table(context, header, rows),
  };

  Widget _heading(BuildContext context, int level, String text) {
    final theme = Theme.of(context);
    final style = switch (level) {
      1 => theme.textTheme.headlineSmall,
      2 => theme.textTheme.titleLarge,
      _ => theme.textTheme.titleMedium,
    };
    return Padding(
      padding: EdgeInsets.only(top: level == 1 ? 8 : 20, bottom: 8),
      child: _text(context, text, style),
    );
  }

  Widget _paragraph(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: _text(context, text, Theme.of(context).textTheme.bodyMedium),
  );

  Widget _quote(BuildContext context, String text) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 3),
        ),
        color: theme.colorScheme.surfaceContainerHighest,
      ),
      child: _text(context, text, theme.textTheme.bodySmall),
    );
  }

  Widget _listItem(BuildContext context, String marker, String text) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 24, child: Text(marker, style: style)),
          Expanded(child: _text(context, text, style)),
        ],
      ),
    );
  }

  Widget _table(
    BuildContext context,
    List<String> header,
    List<List<String>> rows,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Table(
        border: TableBorder.all(
          color: theme.dividerColor,
          borderRadius: BorderRadius.circular(6),
        ),
        defaultVerticalAlignment: TableCellVerticalAlignment.top,
        children: [
          TableRow(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
            ),
            children: [
              for (final cell in header)
                _cell(context, cell, theme.textTheme.labelLarge),
            ],
          ),
          for (final row in rows)
            TableRow(
              children: [
                // Pad short rows so every TableRow has the same cell count,
                // which Table requires.
                for (var i = 0; i < header.length; i++)
                  _cell(
                    context,
                    i < row.length ? row[i] : '',
                    theme.textTheme.bodySmall,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, String text, TextStyle? style) => Padding(
    padding: const EdgeInsets.all(8),
    child: _text(context, text, style),
  );

  Widget _text(BuildContext context, String source, TextStyle? style) {
    final spans = parseInline(source);
    // One plain run is the common case; no need to build a RichText for it.
    if (spans.length == 1 && !spans.first.bold) {
      return Text(spans.first.text, style: style);
    }
    return Text.rich(
      TextSpan(
        children: [
          for (final span in spans)
            TextSpan(
              text: span.text,
              style: span.bold
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : null,
            ),
        ],
      ),
      style: style,
    );
  }
}
