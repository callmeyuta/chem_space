import 'package:flutter/material.dart';

import 'tex.dart';

/// Shows the small Markdown subset teachers and students write, with LaTeX:
///
/// - `# Heading`, `## Heading`
/// - `- item` or `* item` bullet lists, `1. item` numbered lists
/// - `**bold**`, `*italic*`, `` `code` ``
/// - `$inline math$` and `$$display math$$` (display math may sit inside a paragraph)
///
/// Anything else is shown as plain text, so an odd character never hides an answer.
class MarkdownTex extends StatelessWidget {
  const MarkdownTex(this.source, {super.key, this.style});
  final String source;
  final TextStyle? style;

  static final _display = RegExp(r'\$\$([\s\S]+?)\$\$');
  static final _inline = RegExp(r'\$([^$\n]+?)\$|\*\*(.+?)\*\*|(?<![\w*])\*(?!\s)(.+?)\*(?!\w)|`([^`]+)`');
  static final _bullet = RegExp(r'^\s*[-*]\s+');
  static final _numbered = RegExp(r'^\s*(\d+)[.)]\s+');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = style ?? theme.textTheme.bodyMedium!;
    final blocks = <Widget>[];

    void addText(String text) {
      for (final para in text.split(RegExp(r'\n\s*\n'))) {
        final lines = para.split('\n').where((l) => l.trim().isNotEmpty).toList();
        var plain = <String>[];
        void flush() {
          if (plain.isEmpty) return;
          blocks.add(Text.rich(TextSpan(children: _spans(plain.join('\n'), base, theme)), style: base));
          plain = [];
        }

        for (final line in lines) {
          final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line.trim());
          final bullet = _bullet.firstMatch(line);
          final number = _numbered.firstMatch(line);
          if (heading != null) {
            flush();
            final level = heading[1]!.length;
            final hs = (level == 1 ? theme.textTheme.titleLarge : theme.textTheme.titleMedium)!
                .copyWith(fontWeight: FontWeight.w800);
            blocks.add(Text.rich(TextSpan(children: _spans(heading[2]!, hs, theme)), style: hs));
          } else if (bullet != null || number != null) {
            flush();
            final marker = bullet != null ? '•' : '${number![1]}.';
            final body = line.substring((bullet ?? number)!.end);
            blocks.add(Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 22, child: Text(marker, style: base)),
                Expanded(child: Text.rich(TextSpan(children: _spans(body, base, theme)), style: base)),
              ]),
            ));
          } else {
            plain.add(line);
          }
        }
        flush();
      }
    }

    var last = 0;
    for (final m in _display.allMatches(source)) {
      addText(source.substring(last, m.start));
      blocks.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Center(child: TexLine(m[1]!.trim(), style: base.copyWith(fontSize: (base.fontSize ?? 14) * 1.15))),
      ));
      last = m.end;
    }
    addText(source.substring(last));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, b) in blocks.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 6), child: b),
      ],
    );
  }

  static List<InlineSpan> _spans(String text, TextStyle base, ThemeData theme) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _inline.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      if (m[1] != null) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          // A formula wider than the line (e.g. a worked step on a phone) shrinks to fit instead of overflowing.
          child: FittedBox(fit: BoxFit.scaleDown, child: TexText(m[1]!.trim(), style: base)),
        ));
      } else if (m[2] != null) {
        spans.add(TextSpan(text: m[2], style: const TextStyle(fontWeight: FontWeight.w700)));
      } else if (m[3] != null) {
        spans.add(TextSpan(text: m[3], style: const TextStyle(fontStyle: FontStyle.italic)));
      } else {
        spans.add(TextSpan(
          text: m[4],
          style: TextStyle(fontFamily: 'monospace', backgroundColor: theme.colorScheme.surfaceContainerHighest),
        ));
      }
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return spans;
  }
}
