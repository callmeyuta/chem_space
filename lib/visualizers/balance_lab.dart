import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../chem/elements.dart';
import '../chem/equation.dart';
import '../l10n/tr.dart';
import '../widgets/controls.dart';
import 'chem_draw.dart';
import 'common.dart';

/// "Fe₂O₃" → LaTeX with upright letters and proper subscripts.
String formulaTex(String formula) {
  const sub = '₀₁₂₃₄₅₆₇₈₉';
  return formula.replaceAllMapped(RegExp('[A-Za-z]+|[$sub]+'), (m) {
    final t = m[0]!;
    return sub.contains(t[0]) ? '_{${t.split('').map(sub.indexOf).join()}}' : '\\text{$t}';
  });
}

const _known = <String, MoleculeSketch>{
  'H₂': molH2, 'O₂': molO2, 'N₂': molN2, 'H₂O': molH2O, 'NH₃': molNH3, 'CH₄': molCH4, //
  'CO₂': molCO2, 'Fe₂O₃': molFe2O3, 'MgO': molMgO, 'C₃H₈': molC3H8,
};

/// The drawing for a formula: a real shape when we have one, otherwise a cluster with the right atoms.
MoleculeSketch sketchFor(String formula, Map<String, int> atoms) => _known[formula] ?? _cluster(atoms);

MoleculeSketch _cluster(Map<String, int> atoms) {
  // Central atoms first, oxygen around them, hydrogen outside.
  int rank(String e) => e == 'H' ? 2 : (e == 'O' ? 1 : 0);
  final list = [for (final e in atoms.entries) ...List.filled(e.value, e.key)]..sort((a, b) => rank(a) - rank(b));
  // Places on a honeycomb, nearest to the middle first.
  const d = 1.55;
  final spots = <(double, double)>[
    for (var q = -5; q <= 5; q++)
      for (var r = -5; r <= 5; r++) (d * (q + r / 2), d * r * math.sqrt(3) / 2),
  ]..sort((a, b) {
      final x = a.$1 * a.$1 + a.$2 * a.$2, y = b.$1 * b.$1 + b.$2 * b.$2;
      return (x - y).abs() > 1e-6 ? x.compareTo(y) : math.atan2(a.$2, a.$1).compareTo(math.atan2(b.$2, b.$1));
    });
  final used = spots.take(list.length).toList();
  final cx = (used.map((p) => p.$1).reduce(math.min) + used.map((p) => p.$1).reduce(math.max)) / 2;
  final cy = (used.map((p) => p.$2).reduce(math.min) + used.map((p) => p.$2).reduce(math.max)) / 2;
  return MoleculeSketch([for (final (i, e) in list.indexed) (e, used[i].$1 - cx, used[i].$2 - cy)]);
}

class BalanceLab extends StatefulWidget {
  const BalanceLab({super.key});

  @override
  State<BalanceLab> createState() => _BalanceLabState();
}

class _BalanceLabState extends State<BalanceLab> {
  static const _levels = ['Easy', 'Medium', 'Hard', 'Type your own'];

  int level = 0;
  ReactionPreset? preset = reactionPresets.first;
  late Equation eq = preset!.equation;
  late List<MoleculeSketch> sketches = _draw(eq);
  List<int> k = [1, 1, 1];
  String hint = '';
  String error = '';
  bool helped = false;
  final solved = <String>{};
  final _typed = TextEditingController(text: 'Fe3O4 + H2 -> Fe + H2O');

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  static List<MoleculeSketch> _draw(Equation e) => [for (final (i, f) in e.all.indexed) sketchFor(f, e.atoms[i])];

  void _load(Equation e, ReactionPreset? p) {
    eq = e;
    preset = p;
    sketches = _draw(e);
    k = List.filled(e.all.length, 1);
    hint = error = '';
    helped = false;
  }

  void _setLevel(int l) => setState(() {
        level = l;
        l < 3 ? _load(reactionPresets.firstWhere((p) => p.level == l).equation, reactionPresets.firstWhere((p) => p.level == l)) : _parse();
      });

  void _parse() {
    try {
      _load(Equation.parse(_typed.text), null);
    } on EquationError catch (e) {
      error = tl(e.message);
    }
  }

  bool get done => _same(k, eq.answer);
  static bool _same(List<int> a, List<int> b) => a.length == b.length && a.indexed.every((x) => x.$2 == b[x.$1]);

  void _set(int i, int v) => setState(() {
        k = [...k]..[i] = v;
        hint = '';
        if (done && !helped && preset != null) solved.add(preset!.title);
      });

  void _hint({bool apply = false}) => setState(() {
        final h = eq.hint(k);
        if (h == null) return;
        helped = true;
        hint = tl(h.text);
        if (apply) k = [...k]..[h.species] = h.number;
      });

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final theme = Theme.of(context);
    final ok = eq.balanced(k);
    final t = eq.tally(k);
    final most = eq.answer.reduce(math.max);
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _BalancePainter(eq, sketches, k, c)),
      readouts: [
        Readout(tl('Equation'), done ? tl('Balanced!') : (ok ? tl('Balanced, but can be simplified') : tl('Not balanced yet')),
            color: done ? c.good : (ok ? c.accent : c.danger)),
        Readout(tl('Solved without help'), '${solved.length} / ${reactionPresets.length}', color: c.primary),
        for (final e in t.entries)
          Readout(tl('{0} atoms', [e.key]), '${e.value.$1} → ${e.value.$2}', color: e.value.$1 == e.value.$2 ? c.good : c.danger),
      ],
      controls: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, l) in _levels.indexed) ChoiceChip(label: Text(tl(l)), selected: i == level, onSelected: (_) => _setLevel(i)),
        ]),
        SizedBox(height: level < 3 ? 10 : 18),
        if (level < 3)
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in reactionPresets.where((p) => p.level == level))
              ChoiceChip(
                avatar: solved.contains(p.title) ? Icon(Icons.check_circle, size: 18, color: c.good) : null,
                label: Text(tl(p.title)),
                selected: p == preset,
                onSelected: (_) => setState(() => _load(p.equation, p)),
              ),
          ])
        else
          TextField(
            controller: _typed,
            onChanged: (_) => setState(_parse),
            decoration: InputDecoration(
              labelText: tl('Your equation'),
              helperText: tl('Capital letters matter. Example: Ca(OH)2 + HCl -> CaCl2 + H2O'),
              helperMaxLines: 2,
              errorText: error.isEmpty ? null : error,
              errorMaxLines: 3,
              border: const OutlineInputBorder(),
            ),
          ),
        if (preset != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tl(preset!.note), style: theme.textTheme.bodyMedium)),
        const SizedBox(height: 6),
        // While a typed equation has a mistake, the last good one stays on screen but can't be changed.
        if (error.isEmpty) ...[
          for (final (i, f) in eq.all.indexed)
            ParamSlider(
              symbol: formulaTex(f),
              label: i < eq.left.length ? tl('Number of {0} (reactant)', [f]) : tl('Number of {0} (product)', [f]),
              value: k[i].toDouble(),
              min: 1,
              // The same range for all, so it gives nothing away.
              max: math.max(8, most + 3).toDouble(),
              decimals: 0,
              color: i < eq.left.length ? c.primary : c.accent,
              onChanged: (v) => _set(i, v.round()),
            ),
          if (hint.isNotEmpty || done)
            Semantics(
              liveRegion: true,
              child: Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: (done ? c.good : c.accent).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border(left: BorderSide(color: done ? c.good : c.accent, width: 4))),
                child: Text(done ? tl('Balanced! Every atom on the left is also on the right.') : hint, style: theme.textTheme.bodyMedium),
              ),
            ),
          const SizedBox(height: 6),
          Wrap(spacing: 6, children: [
            TextButton.icon(onPressed: done ? null : _hint, icon: const Icon(Icons.lightbulb_outline), label: Text(tl('Hint'))),
            TextButton.icon(onPressed: done ? null : () => _hint(apply: true), icon: const Icon(Icons.redo_outlined), label: Text(tl('Do one step'))),
            TextButton.icon(
                onPressed: () => setState(() {
                      helped = true;
                      hint = '';
                      k = [...eq.answer];
                    }),
                icon: const Icon(Icons.visibility_outlined),
                label: Text(tl('Show the answer'))),
            TextButton.icon(onPressed: () => setState(() => _load(eq, preset)), icon: const Icon(Icons.replay_outlined), label: Text(tl('Start again'))),
          ]),
        ],
      ],
    );
  }
}

class _BalancePainter extends CustomPainter {
  _BalancePainter(this.eq, this.sketches, this.k, this.c);
  final Equation eq;
  final List<MoleculeSketch> sketches;
  final List<int> k;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final n = eq.left.length;
    String side(List<String> s, int from) => [for (final (i, f) in s.indexed) '${k[from + i] == 1 ? '' : '${k[from + i]} '}$f'].join(' + ');
    final title = '${side(eq.left, 0)}  →  ${side(eq.right, n)}';
    drawText(canvas, title, Offset(size.width / 2, 12),
        color: eq.balanced(k) ? c.good : c.text,
        size: math.min(20, size.width / title.length * 1.6),
        weight: FontWeight.w800,
        anchor: Alignment.topCenter);

    final top = 48.0, bottom = size.height * 0.68;
    final w = size.width / 2 - 34;
    _molecules(canvas, Rect.fromLTRB(12, top, 12 + w, bottom), 0, n);
    _molecules(canvas, Rect.fromLTRB(size.width - 12 - w, top, size.width - 12, bottom), n, k.length);
    drawArrow(canvas, Offset(size.width / 2 - 16, (top + bottom) / 2), Offset(size.width / 2 + 16, (top + bottom) / 2), c.axis, width: 3);

    // Tally: one row per element, one square per atom, meeting in the middle.
    final t = eq.tally(k);
    final rowH = math.min(30.0, (size.height - bottom - 16) / t.length);
    final most = t.values.map((v) => math.max(v.$1, v.$2)).reduce(math.max);
    final cell = math.min(rowH - 6, (size.width / 2 - 70) / most);
    for (final (i, e) in t.entries.indexed) {
      final y = bottom + 14 + rowH * (i + 0.5);
      final same = e.value.$1 == e.value.$2;
      drawAtom(canvas, Offset(size.width / 2, y), rowH * 0.42, e.key, c);
      _bar(canvas, Offset(size.width / 2 - 24, y), -1, e.value.$1, cell, rowH - 6, e.key);
      _bar(canvas, Offset(size.width / 2 + 24, y), 1, e.value.$2, cell, rowH - 6, e.key);
      final color = same ? c.good : c.danger;
      final s = math.min(14.0, rowH * 0.7);
      drawText(canvas, '${e.value.$1}', Offset(size.width / 2 - 30 - cell * e.value.$1, y), color: color, size: s, weight: FontWeight.w800, anchor: Alignment.centerRight);
      drawText(canvas, '${e.value.$2} ${same ? '✓' : '✗'}', Offset(size.width / 2 + 30 + cell * e.value.$2, y), color: color, size: s, weight: FontWeight.w800, anchor: Alignment.centerLeft);
    }
  }

  /// One square per atom, or a plain bar when the squares would be too thin to count.
  void _bar(Canvas canvas, Offset from, int dir, int count, double cell, double height, String el) {
    final rim = strokePaint(c.axis.withValues(alpha: 0.6), 0.8);
    void box(Rect r) {
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(3));
      canvas.drawRRect(rr, fillPaint(atomColor(el)));
      canvas.drawRRect(rr, rim);
    }

    if (cell < 5) {
      box(Rect.fromPoints(from + Offset(0, -height / 2 + 1), from + Offset(dir * cell * count, height / 2 - 1)));
      return;
    }
    for (var i = 0; i < count; i++) {
      box(Rect.fromCenter(center: from + Offset(dir * cell * (i + 0.5), 0), width: cell - 2, height: cell - 2));
    }
  }

  void _molecules(Canvas canvas, Rect box, int from, int to) {
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), strokePaint(c.gridStrong, 1.2));
    // Each substance gets its own column; every molecule is drawn at the same scale.
    final colW = box.width / (to - from);
    var r = 17.0;
    final cols = <int>[];
    for (var i = from; i < to; i++) {
      var bestR = 0.0, bestCols = 1;
      for (var cc = 1; cc <= k[i]; cc++) {
        final rows = (k[i] / cc).ceil();
        final rr = math.min(colW / cc / (sketches[i].width + 0.5), box.height / rows / (sketches[i].height + 0.5));
        if (rr > bestR) {
          bestR = rr;
          bestCols = cc;
        }
      }
      r = math.min(r, bestR);
      cols.add(bestCols);
    }
    for (var i = from; i < to; i++) {
      final cc = cols[i - from], rows = (k[i] / cc).ceil();
      for (var j = 0; j < k[i]; j++) {
        sketches[i].draw(canvas,
            Offset(box.left + colW * (i - from) + colW * (j % cc + 0.5) / cc, box.top + box.height * (j ~/ cc + 0.5) / rows), r, c,
            labels: r > 9);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
