import 'package:flutter/material.dart';

import '../l10n/app_language.dart';
import '../widgets/tex.dart';
import 'question.dart';

/// The formula a calculation question uses, with a box for each quantity: the student types the
/// numbers from the question and the result updates as they type, so they don't have to go back
/// to the lesson's lab to work it out.
class FormulaCalculator extends StatefulWidget {
  const FormulaCalculator({super.key, required this.formulas});
  final List<Formula> formulas;

  @override
  State<FormulaCalculator> createState() => _FormulaCalculatorState();
}

class _FormulaCalculatorState extends State<FormulaCalculator> {
  int _which = 0;

  /// Starts closed, showing only the formula: the student works the answer out first and opens the
  /// calculator to check it, instead of the box doing the question for them.
  bool _open = false;
  late List<TextEditingController> _boxes = _makeBoxes();

  Formula get _formula => widget.formulas[_which];

  List<TextEditingController> _makeBoxes() => [
        for (final q in _formula.inputs) TextEditingController(text: q.preset == null ? '' : _plain(q.preset!)),
      ];

  /// Presets such as 3.986e14 are shown the way the question writes them, e.g. 3.986e14.
  static String _plain(double v) {
    final s = num2(v, 4);
    return v.abs() >= 1e6 ? v.toStringAsExponential().replaceFirst(RegExp(r'\.?0+e'), 'e').replaceFirst('e+', 'e') : s;
  }

  void _choose(int i) {
    for (final b in _boxes) {
      b.dispose();
    }
    setState(() {
      _which = i;
      _boxes = _makeBoxes();
    });
  }

  @override
  void dispose() {
    for (final b in _boxes) {
      b.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = _formula;
    final values = [for (final b in _boxes) parseAnswer(b.text)];
    final ready = values.every((v) => v != null);
    final result = ready ? f.compute([for (final v in values) v!]) : null;
    final shown = result == null || !result.isFinite ? '—' : num2(result, 4);

    return Container(
      key: const ValueKey('practice.calculator'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        color: theme.colorScheme.surfaceContainerLow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.functions, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(context.tr('practice.calc.title'),
                style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 2),
        Text(context.tr(_open ? 'practice.calc.hint' : 'practice.calc.closedHint'),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        if (!_open) ...[
          const SizedBox(height: 10),
          Center(child: TexLine(f.tex, style: theme.textTheme.titleMedium)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('practice.calc.open'),
              onPressed: () => setState(() => _open = true),
              icon: const Icon(Icons.calculate_outlined, size: 18),
              label: Text(context.tr('practice.calc.open')),
            ),
          ),
        ] else ...[
        if (widget.formulas.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final (i, g) in widget.formulas.indexed)
              ChoiceChip(
                label: TexText(g.result.symbol),
                selected: i == _which,
                onSelected: (_) => _choose(i),
              ),
          ]),
        ],
        const SizedBox(height: 10),
        Center(child: TexLine(f.tex, style: theme.textTheme.titleMedium)),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, q) in f.inputs.indexed)
            SizedBox(
              width: 150,
              child: TextField(
                key: ValueKey('practice.calc.$i'),
                controller: _boxes[i],
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  border: const OutlineInputBorder(),
                  label: TexText(q.symbol),
                  suffixText: q.unit.isEmpty ? null : q.unit,
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            TexText(f.result.symbol, style: theme.textTheme.titleMedium),
            Text('  =  ', style: theme.textTheme.titleMedium),
            Flexible(
              child: Text(
                f.result.unit.isEmpty || shown == '—' ? shown : '$shown ${f.result.unit}',
                key: const ValueKey('practice.calc.result'),
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ]),
        ),
        ],
      ]),
    );
  }
}
