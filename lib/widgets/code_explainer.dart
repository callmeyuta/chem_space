import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import 'package:flutter/services.dart';

import '../models/topic.dart';

const _codeFont = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: ['Consolas', 'Menlo', 'Roboto Mono', 'Courier New'],
  fontSize: 13.5,
  height: 1.55,
);

const _keywords = {
  // Python
  'import', 'def', 'return', 'if', 'else', 'elif', 'for', 'in', 'while', 'global', 'None', 'True', 'False', 'and', 'or',
  'not', 'is', 'print', 'range',
  // C / Arduino
  'const', 'int', 'float', 'double', 'void', 'unsigned', 'long', 'bool', 'HIGH', 'LOW', 'OUTPUT', 'INPUT',
};

final _token = RegExp(r'''("[^"]*"|'[^']*'|\b\d+\.?\d*\b|\b[A-Za-z_]\w*\b|\s+|.)''');

/// Tiny syntax highlighter: keywords, numbers, strings and function calls.
List<TextSpan> _highlight(String line) {
  final spans = <TextSpan>[];
  final matches = _token.allMatches(line).toList();
  for (var i = 0; i < matches.length; i++) {
    final t = matches[i].group(0)!;
    Color color = const Color(0xFFE2E8F0);
    if (t.startsWith('"') || t.startsWith("'")) {
      color = const Color(0xFFA5D6A7);
    } else if (RegExp(r'^\d').hasMatch(t)) {
      color = const Color(0xFFFFB74D);
    } else if (_keywords.contains(t)) {
      color = const Color(0xFFC792EA);
    } else if (RegExp(r'^[A-Za-z_]').hasMatch(t) && i + 1 < matches.length && matches[i + 1].group(0) == '(') {
      color = const Color(0xFF82AAFF);
    }
    spans.add(TextSpan(text: t, style: TextStyle(color: color)));
  }
  return spans;
}

/// Shows a code example line by line. Tap a line to see what it does.
class CodeExplainer extends StatefulWidget {
  const CodeExplainer({super.key, required this.code});
  final CodeExample code;

  @override
  State<CodeExplainer> createState() => _CodeExplainerState();
}

class _CodeExplainerState extends State<CodeExplainer> {
  int? selected;
  bool explainAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = widget.code;
    final sel = selected == null ? null : code.lines[selected!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(code.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            Chip(label: Text(code.language), visualDensity: VisualDensity.compact),
            IconButton(
              tooltip: context.tr('code.copy'),
              icon: const Icon(Icons.copy_rounded, size: 20),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code.source));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('code.copied'))));
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: const Color(0xFF0F172A),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: box.maxWidth),
                  child: IntrinsicWidth(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < code.lines.length; i++) _line(i, code.lines[i]),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Notes differ in height: grow or shrink the box smoothly, and keep both notes pinned to the top
        // while they cross-fade, so the text doesn't jump. The new note comes in fast, the old one leaves faster.
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          reverseDuration: const Duration(milliseconds: 120),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, if (current != null) current],
          ),
          child: Container(
            key: ValueKey(selected),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: sel == null
                ? Row(children: [
                    Icon(Icons.touch_app_outlined, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text(context.tr('code.tapHint'))),
                  ])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('code.line', {'n': selected! + 1}), style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary)),
                      const SizedBox(height: 4),
                      Text(sel.code.trim(), style: _codeFont.copyWith(color: theme.colorScheme.onPrimaryContainer)),
                      const SizedBox(height: 6),
                      Text(sel.note ?? context.tr('code.nothingSpecial'), style: theme.textTheme.bodyMedium),
                    ],
                  ),
          ),
        )),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => explainAll = !explainAll),
            icon: Icon(explainAll ? Icons.expand_less : Icons.list_alt_outlined),
            label: Text(explainAll ? context.tr('code.hideExplain') : context.tr('code.explainAll')),
          ),
        ),
        if (explainAll)
          for (var i = 0; i < code.lines.length; i++)
            if ((code.lines[i].note ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 30,
                      child: Text('${i + 1}', style: _codeFont.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(code.lines[i].code.trim(), style: _codeFont.copyWith(fontSize: 12.5)),
                          Text(code.lines[i].note!, style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        if (code.inputs.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(context.tr('code.needs'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final v in code.inputs)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: v.symbol, style: _codeFont.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
                TextSpan(text: '  ${v.name}${v.unit == '—' ? '' : ', ${v.unit}'}: ', style: theme.textTheme.bodySmall),
                TextSpan(text: v.meaning, style: theme.textTheme.bodyMedium),
              ])),
            ),
        ],
        if (code.tips.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(context.tr('code.tips'), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final tip in code.tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lightbulb_outline, size: 18, color: theme.colorScheme.tertiary),
                const SizedBox(width: 8),
                Expanded(child: Text(tip)),
              ]),
            ),
        ],
      ],
    );
  }

  Widget _line(int i, CodeLine line) {
    final hasNote = (line.note ?? '').isNotEmpty;
    final isSel = selected == i;
    return InkWell(
      onTap: hasNote ? () => setState(() => selected = isSel ? null : i) : null,
      child: Container(
        color: isSel ? const Color(0xFF1E3A5F) : Colors.transparent,
        padding: const EdgeInsets.only(right: 16),
        child: Row(
          children: [
            SizedBox(
              width: 38,
              child: Text('${i + 1}', textAlign: TextAlign.right, style: _codeFont.copyWith(color: const Color(0xFF55657F))),
            ),
            SizedBox(
              width: 18,
              child: Text(hasNote ? '•' : '', textAlign: TextAlign.center, style: _codeFont.copyWith(color: const Color(0xFF4FC3F7))),
            ),
            Text.rich(TextSpan(style: _codeFont, children: _highlight(line.code.isEmpty ? ' ' : line.code)), softWrap: false),
          ],
        ),
      ),
    );
  }
}
