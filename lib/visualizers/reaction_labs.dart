import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../chem/chemistry.dart';
import '../chem/elements.dart';
import '../l10n/tr.dart';
import '../widgets/controls.dart';
import 'chem_draw.dart';
import 'common.dart';

// ───────────────────────────── Balancing equations ─────────────────────────────

class Species {
  const Species(this.formula, this.molecule);
  final String formula;
  final MoleculeSketch molecule;
}

enum Reaction {
  water('Water', [Species('H₂', molH2), Species('O₂', molO2)], [Species('H₂O', molH2O)], [2, 1, 2]),
  ammonia('Ammonia', [Species('N₂', molN2), Species('H₂', molH2)], [Species('NH₃', molNH3)], [1, 3, 2]),
  methane('Burning methane', [Species('CH₄', molCH4), Species('O₂', molO2)], [Species('CO₂', molCO2), Species('H₂O', molH2O)], [1, 2, 1, 2]),
  rust('Rusting', [Species('Fe', molFe), Species('O₂', molO2)], [Species('Fe₂O₃', molFe2O3)], [4, 3, 2]),
  propane('Burning propane', [Species('C₃H₈', molC3H8), Species('O₂', molO2)], [Species('CO₂', molCO2), Species('H₂O', molH2O)], [1, 5, 3, 4]);

  const Reaction(this.title, this.left, this.right, this.answer);
  final String title;
  final List<Species> left, right;

  /// The smallest whole-number coefficients.
  final List<int> answer;

  List<Species> get all => [...left, ...right];

  /// element → (atoms on the left, atoms on the right).
  Map<String, (int, int)> tally(List<int> k) {
    final m = <String, (int, int)>{};
    for (final (i, s) in all.indexed) {
      for (final e in s.molecule.count.entries) {
        final (l, r) = m[e.key] ?? (0, 0);
        m[e.key] = i < left.length ? (l + k[i] * e.value, r) : (l, r + k[i] * e.value);
      }
    }
    return m;
  }

  bool balanced(List<int> k) => tally(k).values.every((v) => v.$1 == v.$2);
}

class BalanceLab extends StatefulWidget {
  const BalanceLab({super.key});

  @override
  State<BalanceLab> createState() => _BalanceLabState();
}

class _BalanceLabState extends State<BalanceLab> {
  Reaction rx = Reaction.water;
  List<int> k = [1, 1, 1];

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final ok = rx.balanced(k);
    final simplest = k.reduce((a, b) => a.gcd(b)) == 1;
    final t = rx.tally(k);
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _BalancePainter(rx, k, c)),
      readouts: [
        Readout(tl('Equation'), ok ? (simplest ? tl('Balanced!') : tl('Balanced, but can be simplified')) : tl('Not balanced yet'),
            color: ok ? (simplest ? c.good : c.accent) : c.danger),
        for (final e in t.entries)
          Readout(tl('{0} atoms', [e.key]), '${e.value.$1} → ${e.value.$2}', color: e.value.$1 == e.value.$2 ? c.good : c.danger),
      ],
      controls: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in Reaction.values)
            ChoiceChip(
                label: Text(tl(r.title)),
                selected: r == rx,
                onSelected: (_) => setState(() {
                      rx = r;
                      k = List.filled(r.all.length, 1);
                    })),
        ]),
        const SizedBox(height: 6),
        for (final (i, s) in rx.all.indexed)
          ParamSlider(
            symbol: formulaTex(s.formula),
            label: i < rx.left.length ? tl('Number of {0} (reactant)', [s.formula]) : tl('Number of {0} (product)', [s.formula]),
            value: k[i].toDouble(),
            min: 1,
            max: 8,
            decimals: 0,
            color: i < rx.left.length ? c.primary : c.accent,
            onChanged: (v) => setState(() => k = [...k]..[i] = v.round()),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: () => setState(() => k = [...rx.answer]), icon: const Icon(Icons.visibility_outlined), label: Text(tl('Show the answer'))),
        ),
      ],
    );
  }
}

class _BalancePainter extends CustomPainter {
  _BalancePainter(this.rx, this.k, this.c);
  final Reaction rx;
  final List<int> k;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    String side(List<Species> s, int from) => [for (final (i, x) in s.indexed) '${k[from + i] == 1 ? '' : '${k[from + i]} '}${x.formula}'].join(' + ');
    final ok = rx.balanced(k);
    drawText(canvas, '${side(rx.left, 0)}  →  ${side(rx.right, rx.left.length)}', Offset(size.width / 2, 12),
        color: ok ? c.good : c.text, size: 20, weight: FontWeight.w800, anchor: Alignment.topCenter);

    final top = 48.0, bottom = size.height * 0.68;
    final w = size.width / 2 - 34;
    _molecules(canvas, Rect.fromLTRB(12, top, 12 + w, bottom), rx.left, 0);
    _molecules(canvas, Rect.fromLTRB(size.width - 12 - w, top, size.width - 12, bottom), rx.right, rx.left.length);
    drawArrow(canvas, Offset(size.width / 2 - 16, (top + bottom) / 2), Offset(size.width / 2 + 16, (top + bottom) / 2), c.axis, width: 3);

    // Tally: one row per element, one square per atom, meeting in the middle.
    final t = rx.tally(k);
    final rowH = math.min(30.0, (size.height - bottom - 16) / t.length);
    final most = t.values.map((v) => math.max(v.$1, v.$2)).reduce(math.max);
    final cell = math.min(rowH - 6, (size.width / 2 - 70) / most);
    for (final (i, e) in t.entries.indexed) {
      final y = bottom + 14 + rowH * (i + 0.5);
      final same = e.value.$1 == e.value.$2;
      drawAtom(canvas, Offset(size.width / 2, y), rowH * 0.42, e.key, c);
      for (var n = 0; n < e.value.$1; n++) {
        _cell(canvas, Offset(size.width / 2 - 24 - cell * (n + 0.5), y), cell, e.key);
      }
      for (var n = 0; n < e.value.$2; n++) {
        _cell(canvas, Offset(size.width / 2 + 24 + cell * (n + 0.5), y), cell, e.key);
      }
      final color = same ? c.good : c.danger;
      drawText(canvas, '${e.value.$1}', Offset(size.width / 2 - 30 - cell * e.value.$1, y), color: color, size: 14, weight: FontWeight.w800, anchor: Alignment.centerRight);
      drawText(canvas, '${e.value.$2} ${same ? '✓' : '✗'}', Offset(size.width / 2 + 30 + cell * e.value.$2, y), color: color, size: 14, weight: FontWeight.w800, anchor: Alignment.centerLeft);
    }
  }

  void _cell(Canvas canvas, Offset at, double cell, String el) {
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: cell - 2, height: cell - 2), const Radius.circular(3));
    canvas.drawRRect(r, fillPaint(atomColor(el)));
    canvas.drawRRect(r, strokePaint(c.axis.withValues(alpha: 0.6), 0.8));
  }

  void _molecules(Canvas canvas, Rect box, List<Species> species, int from) {
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), strokePaint(c.gridStrong, 1.2));
    // Each substance gets its own column; every molecule is drawn at the same scale.
    final colW = box.width / species.length;
    var r = 17.0;
    final cols = <int>[];
    for (final (i, s) in species.indexed) {
      final n = k[from + i];
      var bestR = 0.0, bestCols = 1;
      for (var cc = 1; cc <= n; cc++) {
        final rows = (n / cc).ceil();
        final rr = math.min(colW / cc / (s.molecule.width + 0.5), box.height / rows / (s.molecule.height + 0.5));
        if (rr > bestR) {
          bestR = rr;
          bestCols = cc;
        }
      }
      r = math.min(r, bestR);
      cols.add(bestCols);
    }
    for (final (i, s) in species.indexed) {
      final n = k[from + i], cc = cols[i], rows = (n / cc).ceil();
      for (var j = 0; j < n; j++) {
        s.molecule.draw(
            canvas,
            Offset(box.left + colW * i + colW * (j % cc + 0.5) / cc, box.top + box.height * (j ~/ cc + 0.5) / rows),
            r,
            c,
            labels: r > 9);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Moles and the limiting reactant ─────────────────────────────

class _LimitingSet {
  const _LimitingSet(this.title, this.species, this.k, this.molar);
  final String title;
  final List<Species> species;
  final List<int> k;
  final List<double> molar;
}

const _sets = [
  _LimitingSet('2 H₂ + O₂ → 2 H₂O', [Species('H₂', molH2), Species('O₂', molO2), Species('H₂O', molH2O)], [2, 1, 2], [2.016, 31.998, 18.015]),
  _LimitingSet('N₂ + 3 H₂ → 2 NH₃', [Species('N₂', molN2), Species('H₂', molH2), Species('NH₃', molNH3)], [1, 3, 2], [28.014, 2.016, 17.031]),
  _LimitingSet('2 Mg + O₂ → 2 MgO', [Species('Mg', molMg), Species('O₂', molO2), Species('MgO', molMgO)], [2, 1, 2], [24.305, 31.998, 40.304]),
];

class LimitingLab extends StatefulWidget {
  const LimitingLab({super.key});

  @override
  State<LimitingLab> createState() => _LimitingLabState();
}

class _LimitingLabState extends State<LimitingLab> with SingleTickerProviderStateMixin {
  int which = 0;
  double mA = 4, mB = 48;
  late final SimClock clock = SimClock(this);

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  void _update(VoidCallback f) => setState(() {
        f();
        clock.reset();
      });

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final s = _sets[which];
    final run = LimitingRun(mA: mA, mB: mB, molarA: s.molar[0], molarB: s.molar[1], molarC: s.molar[2], a: s.k[0], b: s.k[1], c: s.k[2]);
    final lim = run.limiting;
    final leftover = lim == null ? 0.0 : (lim == 0 ? run.molB(1) * s.molar[1] : run.molA(1) * s.molar[0]);
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _LimitingPainter(s, run, clock, c)),
      toolbar: Row(children: [PlaybackBar(clock: clock), const SizedBox(width: 8), Expanded(child: Text(tl('Restart to run the reaction again.')))]),
      readouts: [
        Readout(tl('Moles of {0}', [s.species[0].formula]), fmt(run.nA, 2), unit: 'mol', color: c.primary),
        Readout(tl('Moles of {0}', [s.species[1].formula]), fmt(run.nB, 2), unit: 'mol', color: c.secondary),
        Readout(tl('Runs out first'), lim == null ? tl('both together') : s.species[lim].formula, color: lim == null ? c.good : c.danger),
        Readout(tl('Product made'), fmt(run.productMass, 1), unit: 'g ${s.species[2].formula}', color: c.accent),
        Readout(tl('Left over'), lim == null ? '0' : fmt(leftover, 1), unit: lim == null ? 'g' : 'g ${s.species[1 - lim].formula}'),
      ],
      controls: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final (i, x) in _sets.indexed)
            ChoiceChip(label: Text(x.title), selected: which == i, onSelected: (_) => _update(() => which = i)),
        ]),
        ParamSlider(symbol: 'm_A', label: tl('Mass of {0}', [s.species[0].formula]), value: mA, min: 1, max: 60, unit: 'g', color: c.primary,
            onChanged: (v) => _update(() => mA = v)),
        ParamSlider(symbol: 'm_B', label: tl('Mass of {0}', [s.species[1].formula]), value: mB, min: 1, max: 60, unit: 'g', color: c.secondary,
            onChanged: (v) => _update(() => mB = v)),
      ],
    );
  }
}

class _LimitingPainter extends CustomPainter {
  _LimitingPainter(this.s, this.run, this.clock, this.c) : super(repaint: clock);
  final _LimitingSet s;
  final LimitingRun run;
  final SimClock clock;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    // One second to look at the start, five to react, then stay finished.
    final f = ((clock.time - 1) / 5).clamp(0.0, 1.0);
    final mol = [run.molA(f), run.molB(f), run.molC(f)];
    final colors = [c.primary, c.secondary, c.accent];
    drawText(canvas, s.title, const Offset(14, 10), color: c.text, size: 16, weight: FontWeight.w800);
    drawText(canvas, f == 0 ? tl('before') : (f == 1 ? tl('finished') : tl('reacting…')), Offset(size.width - 14, 12),
        color: f == 1 ? c.good : c.textDim, size: 13, weight: FontWeight.w700, anchor: Alignment.topRight);

    // Molecules: one drawn for every [per] moles, so the box is never too full to count.
    final box = Rect.fromLTRB(12, 38, size.width - 12, size.height * 0.52);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(12)), strokePaint(c.gridStrong, 1.2));
    final most = math.max(run.nA + run.nB, run.molA(1) + run.molB(1) + run.molC(1));
    final per = niceStep(most, targetTicks: 26);
    final pos = scatter(300, 5);
    const cols = 11, rows = 4;
    // Shuffled grid places, so molecules look random but never overlap.
    final cells = List.generate(cols * rows, (i) => i)..shuffle(math.Random(3));
    var slot = 0;
    final r = math.min(box.width / cols / 4.4, box.height / rows / 3.4);
    for (var i = 0; i < 3; i++) {
      final n = (mol[i] / per).round();
      for (var j = 0; j < n && slot < cells.length; j++, slot++) {
        final cell = cells[slot];
        final wob = Offset(math.sin(clock.time * 1.7 + slot * 2.1), math.cos(clock.time * 1.3 + slot)) * r * 0.25;
        s.species[i].molecule.draw(
            canvas,
            Offset(box.left + box.width * (cell % cols + 0.5 + (pos[slot] - 0.5) * 0.12) / cols,
                    box.top + box.height * (cell ~/ cols + 0.5 + (pos[slot + 100] - 0.5) * 0.12) / rows) +
                wob,
            r,
            c,
            labels: false);
      }
    }
    drawText(canvas, tl('each molecule drawn = {0} mol', [num3(per)]), Offset(size.width - 18, box.bottom + 4), color: c.textDim, size: 11, anchor: Alignment.topRight);

    // Bars in moles.
    final top = size.height * 0.60, bottom = size.height - 40;
    final maxN = [run.nA, run.nB, run.molC(1)].reduce(math.max);
    final lim = run.limiting;
    for (var i = 0; i < 3; i++) {
      final x = size.width * (0.2 + 0.3 * i), w = size.width * 0.14;
      final start = [run.nA, run.nB, run.molC(1)][i];
      double h(double n) => (bottom - top) * n / maxN;
      canvas.drawRect(Rect.fromLTRB(x - w / 2, bottom - h(start), x + w / 2, bottom), strokePaint(colors[i].withValues(alpha: 0.5), 1.2));
      canvas.drawRect(Rect.fromLTRB(x - w / 2, bottom - h(mol[i]), x + w / 2, bottom), fillPaint(colors[i].withValues(alpha: 0.85)));
      drawText(canvas, '${fmt(mol[i], 2)} mol', Offset(x + w / 2 + 6, bottom - 2), color: c.text, size: 12, weight: FontWeight.w700, anchor: Alignment.bottomLeft);
      drawText(canvas, s.species[i].formula, Offset(x, bottom + 6), color: colors[i], size: 15, weight: FontWeight.w800, anchor: Alignment.topCenter);
      if (i == lim) {
        drawText(canvas, tl('limiting'), Offset(x + w / 2 + 6, bottom - 18), color: c.danger, size: 12, weight: FontWeight.w800, anchor: Alignment.bottomLeft);
      }
    }
    canvas.drawLine(Offset(14, bottom), Offset(size.width - 14, bottom), strokePaint(c.axis, 1.4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// A step size without trailing zeros: 0.1, 0.05, 2.
String num3(double v) => v >= 1 ? fmt(v, 0) : fmt(v, 2).replaceFirst(RegExp(r'0$'), '');

// ───────────────────────────── Reaction rate ─────────────────────────────

class RateLab extends StatefulWidget {
  const RateLab({super.key});

  @override
  State<RateLab> createState() => _RateLabState();
}

class _RateLabState extends State<RateLab> with SingleTickerProviderStateMixin {
  static const preExp = 5.0, catalystDrop = 6.0;
  double t = 350, ea = 15, a0 = 1;
  bool catalyst = false;
  late final SimClock clock = SimClock(this);

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final barrier = catalyst ? math.max(2.0, ea - catalystDrop) : ea;
    final k = arrhenius(preExp, barrier, t);
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _RatePainter(t, ea, barrier, k, a0, clock, c)),
      toolbar: Row(children: [PlaybackBar(clock: clock)]),
      readouts: [
        Readout(tl('Rate constant k'), fmt(k, 3), unit: 's⁻¹', color: c.primary),
        Readout(tl('Enough energy to react'), fmt(100 * math.exp(-barrier * 1000 / (gasR * t)), 2), unit: '%', color: c.accent),
        Readout(tl('Starting rate k[A]₀'), fmt(k * a0, 3), unit: 'mol/(L·s)'),
        Readout(tl('Half-life ln 2 / k'), fmt(math.ln2 / k, 1), unit: 's', color: c.good),
      ],
      controls: [
        ParamSlider(symbol: 'T', label: tl('Temperature'), value: t, min: 250, max: 600, unit: 'K', decimals: 0, color: c.danger,
            onChanged: (v) => setState(() => t = v)),
        ParamSlider(symbol: 'E_a', label: tl('Activation energy'), value: ea, min: 8, max: 30, unit: 'kJ/mol', color: c.accent,
            onChanged: (v) => setState(() => ea = v)),
        ParamSlider(symbol: 'A₀', label: tl('Starting concentration'), value: a0, min: 0.2, max: 2, unit: 'mol/L', color: c.primary,
            onChanged: (v) => setState(() => a0 = v)),
        ToggleRow(
            label: tl('Add a catalyst'),
            subtitle: tl('Opens an easier route: the barrier drops by 6 kJ/mol.'),
            value: catalyst,
            onChanged: (v) => setState(() => catalyst = v)),
      ],
    );
  }
}

class _RatePainter extends CustomPainter {
  _RatePainter(this.t, this.ea, this.barrier, this.k, this.a0, this.clock, this.c) : super(repaint: clock);
  final double t, ea, barrier, k, a0;
  final SimClock clock;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;

    // Energy profile.
    final left = Rect.fromLTWH(14, 28, w * 0.42, h * 0.40);
    drawText(canvas, tl('energy along the reaction'), Offset(left.left, 8), color: c.text, size: 12, weight: FontWeight.w700);
    canvas.drawRect(left, strokePaint(c.gridStrong, 1));
    const drop = 12.0, eMax = 34.0, eMin = -16.0;
    double y(double e) => left.bottom - (e - eMin) / (eMax - eMin) * left.height;
    double profile(double x, double top) {
      final step = 1 / (1 + math.exp(-(x - 0.55) * 22)); // reactant level → product level
      final base = -drop * step, hump = math.exp(-math.pow((x - 0.5) / 0.13, 2));
      return base * (1 - hump) + top * hump;
    }

    Path curve(double top) {
      final p = Path();
      for (var i = 0; i <= 80; i++) {
        final x = i / 80, o = Offset(left.left + x * left.width, y(profile(x, top)));
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    if (barrier < ea) drawDashedPath(canvas, curve(ea), strokePaint(c.textDim, 1.4));
    canvas.drawPath(curve(barrier), strokePaint(c.accent, 2.6));
    final mid = left.left + left.width * 0.5;
    drawDashedLine(canvas, Offset(left.left + 6, y(0)), Offset(mid, y(0)), strokePaint(c.textDim, 1));
    drawArrow(canvas, Offset(mid, y(0)), Offset(mid, y(barrier)), c.accent, width: 1.8, head: 8);
    drawText(canvas, 'Eₐ', Offset(mid + 6, y(barrier / 2)), color: c.accent, size: 13, weight: FontWeight.w800, anchor: Alignment.centerLeft);
    drawText(canvas, 'A', Offset(left.left + 12, y(0) + 3), color: c.primary, size: 14, weight: FontWeight.w800);
    drawText(canvas, 'B', Offset(left.right - 20, y(-drop) - 20), color: c.good, size: 14, weight: FontWeight.w800);

    // How molecules share the energy.
    final g = Graph(Rect.fromLTWH(w * 0.5, 28, w * 0.5 - 14, h * 0.40), xMin: 0, xMax: 30, yMin: 0, yMax: 0.25);
    drawText(canvas, tl('how many molecules have each energy'), Offset(g.rect.left, 8), color: c.text, size: 12, weight: FontWeight.w700);
    canvas.drawRect(g.rect, strokePaint(c.gridStrong, 1));
    List<Offset> dist(double temp) => [for (var i = 0; i <= 150; i++) Offset(30 * i / 150, boltzmannEnergy(30 * i / 150, temp))];
    g.plot(canvas, dist(300), strokePaint(c.textDim, 1.2), dashed: true);
    final now = dist(t);
    final tail = [for (final p in now) if (p.dx >= barrier) p];
    if (tail.length > 1) {
      final shade = Path()..moveTo(g.map(tail.first.dx, 0).dx, g.rect.bottom);
      for (final p in tail) {
        final o = g.map(p.dx, p.dy);
        shade.lineTo(o.dx, o.dy);
      }
      shade
        ..lineTo(g.rect.right, g.rect.bottom)
        ..close();
      canvas.drawPath(shade, fillPaint(c.accent.withValues(alpha: 0.6)));
    }
    g.plot(canvas, now, strokePaint(c.danger, 2.4));
    final bx = g.map(barrier, 0).dx;
    canvas.drawLine(Offset(bx, g.rect.top), Offset(bx, g.rect.bottom), strokePaint(c.accent, 1.8));
    final flip = barrier > 20;
    drawText(canvas, tl('Eₐ: only the shaded\nones can react'), Offset(bx + (flip ? -6 : 6), g.rect.top + 24), color: c.accent, size: 11, anchor: flip ? Alignment.topRight : Alignment.topLeft);
    drawText(canvas, tl('dashed: 300 K'), Offset(g.rect.right - 5, g.rect.top + 4), color: c.textDim, size: 10, anchor: Alignment.topRight);
    drawText(canvas, tl('energy (0–30 kJ/mol)'), Offset(g.rect.right, g.rect.bottom + 3), color: c.textDim, size: 10, anchor: Alignment.topRight);

    // Concentrations over time.
    const tEnd = 60.0;
    final time = (clock.time * 6) % (tEnd + 12);
    final shown = math.min(time, tEnd);
    final conc = Graph(Rect.fromLTRB(38, h * 0.57, w - 14, h - 22), xMin: 0, xMax: tEnd, yMin: 0, yMax: 2.1);
    conc.drawFrame(canvas, c, xLabel: 't (s)', yLabel: 'mol/L');
    List<Offset> line(double Function(double) f, double to) => [for (var i = 0; i <= 120; i++) Offset(to * i / 120, f(to * i / 120))];
    double a(double x) => a0 * math.exp(-k * x);
    conc.plot(canvas, line(a, tEnd), strokePaint(c.primary.withValues(alpha: 0.3), 2));
    conc.plot(canvas, line((x) => a0 - a(x), tEnd), strokePaint(c.good.withValues(alpha: 0.3), 2));
    if (shown > 0) {
      conc.plot(canvas, line(a, shown), strokePaint(c.primary, 2.6));
      conc.plot(canvas, line((x) => a0 - a(x), shown), strokePaint(c.good, 2.6));
    }
    canvas.drawCircle(conc.map(shown, a(shown)), 5, fillPaint(c.primary));
    canvas.drawCircle(conc.map(shown, a0 - a(shown)), 5, fillPaint(c.good));
    drawText(canvas, '[A]', conc.map(0, a0) + const Offset(8, -18), color: c.primary, size: 13, weight: FontWeight.w800, background: c.background);
    drawText(canvas, '[B]', conc.map(tEnd, a0 - a(tEnd)) + const Offset(-8, -4), color: c.good, size: 13, weight: FontWeight.w800, anchor: Alignment.bottomRight, background: c.background);
    final half = math.ln2 / k;
    if (half < tEnd) {
      final o = conc.map(half, a0 / 2);
      drawDashedLine(canvas, o, Offset(o.dx, conc.rect.bottom), strokePaint(c.textDim, 1));
      drawText(canvas, 't½', Offset(o.dx + 4, conc.rect.bottom - 4), color: c.textDim, size: 12, anchor: Alignment.bottomLeft);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Equilibrium ─────────────────────────────

class EquilibriumLab extends StatefulWidget {
  const EquilibriumLab({super.key});

  @override
  State<EquilibriumLab> createState() => _EquilibriumLabState();
}

class _EquilibriumLabState extends State<EquilibriumLab> with SingleTickerProviderStateMixin {
  double t = 298, v = 5;
  double n1 = 1, n2 = 0; // moles of N₂O₄ and NO₂
  double _last = 0;
  final history = <(double, double, double)>[]; // time, [N₂O₄], [NO₂]
  late final SimClock clock = SimClock(this)..addListener(_step);

  /// Moves the mixture towards equilibrium. The speed is only for show; where it ends up is exact.
  void _step() {
    final dt = clock.time - _last;
    _last = clock.time;
    if (dt <= 0) return;
    final nitrogen = 2 * n1 + n2;
    final target = No2Equilibrium.no2AtEquilibrium(nitrogen, v, t);
    n2 += (target - n2) * (1 - math.exp(-0.8 * dt));
    n1 = (nitrogen - n2) / 2;
    history.add((clock.time, n1 / v, n2 / v));
    while (history.length > 2 && history.first.$1 < clock.time - 20) {
      history.removeAt(0);
    }
  }

  void _restart() => setState(() {
        n1 = 1;
        n2 = 0;
        t = 298;
        v = 5;
        history.clear();
        _last = 0;
        clock.reset();
      });

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _EquilibriumPainter(this, clock, c)),
      toolbar: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        ValueListenableBuilder(
          valueListenable: clock.runningState,
          builder: (context, running, _) => IconButton.filledTonal(
              tooltip: running ? tl('Pause') : tl('Play'), onPressed: clock.toggle, icon: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded)),
        ),
        IconButton(tooltip: tl('Start again'), onPressed: _restart, icon: const Icon(Icons.replay_rounded)),
        OutlinedButton(onPressed: n1 > 4 ? null : () => setState(() => n1 += 0.5), child: Text(tl('Add 0.5 mol N₂O₄'))),
        OutlinedButton(onPressed: n2 > 4 ? null : () => setState(() => n2 += 0.5), child: Text(tl('Add 0.5 mol NO₂'))),
      ]),
      // Live, because the mixture keeps moving after a slider is let go.
      controls: [
        ListenableBuilder(
          listenable: clock,
          builder: (context, _) => ReadoutBar(items: [
            Readout('[N₂O₄]', fmt(n1 / v, 3), unit: 'mol/L', color: c.primary),
            Readout('[NO₂]', fmt(n2 / v, 3), unit: 'mol/L', color: c.accent),
            Readout('Q', sci(No2Equilibrium.q(n1, n2, v))),
            Readout('K', sci(No2Equilibrium.kc(t)), color: c.good),
          ]),
        ),
        const SizedBox(height: 6),
        ParamSlider(symbol: 'T', label: tl('Temperature'), value: t, min: 260, max: 380, unit: 'K', decimals: 0, color: c.danger,
            onChanged: (x) => setState(() => t = x)),
        ParamSlider(symbol: 'V', label: tl('Volume of the syringe'), value: v, min: 1, max: 10, unit: 'L', color: c.secondary,
            onChanged: (x) => setState(() => v = x)),
      ],
    );
  }
}

class _EquilibriumPainter extends CustomPainter {
  _EquilibriumPainter(this.s, this.clock, this.c) : super(repaint: clock);
  final _EquilibriumLabState s;
  final SimClock clock;
  final VizColors c;
  static final _pos = scatter(400, 11);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final c1 = s.n1 / s.v, c2 = s.n2 / s.v;
    drawText(canvas, 'N₂O₄  ⇌  2 NO₂', const Offset(14, 10), color: c.text, size: 17, weight: FontWeight.w800);
    drawText(canvas, tl('colourless      brown'), const Offset(14, 32), color: c.textDim, size: 11);

    // Gas syringe: the gas is browner when there is more NO₂ along your line of sight.
    final full = Rect.fromLTRB(14, 58, w * 0.40, h * 0.74);
    final gasTop = full.bottom - full.height * (0.12 + 0.80 * s.v / 10);
    final gas = Rect.fromLTRB(full.left, gasTop, full.right, full.bottom);
    canvas.drawRect(gas, fillPaint(const Color(0xFF9A3412).withValues(alpha: (1 - math.exp(-c2 * 4.5)).clamp(0.03, 0.9))));
    canvas.drawRect(Rect.fromLTRB(full.left + 2, gasTop - 10, full.right - 2, gasTop), fillPaint(c.axis));
    canvas.drawRect(Rect.fromLTRB(full.center.dx - 4, full.top - 6, full.center.dx + 4, gasTop - 10), fillPaint(c.axis.withValues(alpha: 0.6)));
    canvas.drawPath(
        Path()
          ..moveTo(full.left, full.top)
          ..lineTo(full.left, full.bottom)
          ..lineTo(full.right, full.bottom)
          ..lineTo(full.right, full.top),
        strokePaint(c.axis, 2.4));
    const r = 4.0, perMole = 14.0;
    final speed = 26 * math.sqrt(s.t / 298);
    var i = 0;
    void dots(double n, bool pair) {
      for (var j = 0; j < (n * perMole).round() && i < 100; j++, i++) {
        final x = bounce(_pos[i] * 400 + clock.time * speed * (0.5 + _pos[i + 100]), gas.width - 4 * r) + gas.left + 2 * r;
        final y = bounce(_pos[i + 200] * 400 + clock.time * speed * (0.5 + _pos[i + 300]), math.max(1, gas.height - 4 * r)) + gas.top + 2 * r;
        final o = Offset(x, y);
        if (pair) {
          canvas.drawCircle(o - const Offset(r * 0.8, 0), r, fillPaint(c.primary));
          canvas.drawCircle(o + const Offset(r * 0.8, 0), r, fillPaint(c.primary));
        } else {
          canvas.drawCircle(o, r, fillPaint(c.accent));
        }
      }
    }

    dots(s.n1, true);
    dots(s.n2, false);
    drawText(canvas, '${fmt(s.v, 1)} L', Offset(full.center.dx, full.bottom + 5), color: c.text, size: 13, weight: FontWeight.w700, anchor: Alignment.topCenter);

    // The last 20 seconds.
    var top = 0.3;
    for (final p in s.history) {
      top = math.max(top, math.max(p.$2, p.$3) * 1.15);
    }
    final t1 = math.max(20.0, clock.time);
    final g = Graph(Rect.fromLTRB(w * 0.40 + 52, 36, w - 14, h * 0.74), xMin: t1 - 20, xMax: t1, yMin: 0, yMax: top);
    g.drawFrame(canvas, c, xLabel: tl('time (s)'), yLabel: 'mol/L');
    g.plot(canvas, [for (final p in s.history) Offset(p.$1, p.$2)], strokePaint(c.primary, 2.6));
    g.plot(canvas, [for (final p in s.history) Offset(p.$1, p.$3)], strokePaint(c.accent, 2.6));
    if (s.history.isNotEmpty) {
      canvas.drawCircle(g.map(s.history.last.$1, c1), 4, fillPaint(c.primary));
      canvas.drawCircle(g.map(s.history.last.$1, c2), 4, fillPaint(c.accent));
    }
    drawText(canvas, 'N₂O₄', Offset(g.rect.right - 60, 14), color: c.primary, size: 13, weight: FontWeight.w800, anchor: Alignment.topRight);
    drawText(canvas, 'NO₂', Offset(g.rect.right, 14), color: c.accent, size: 13, weight: FontWeight.w800, anchor: Alignment.topRight);

    // Q against K on a log scale centred on K.
    final k = No2Equilibrium.kc(s.t), q = No2Equilibrium.q(s.n1, s.n2, s.v);
    final yb = h * 0.89, x0 = 30.0, x1 = w - 30, mid = w / 2;
    final d = q <= 0 ? -2.0 : (log10(q / k)).clamp(-2.0, 2.0).toDouble();
    canvas.drawLine(Offset(x0, yb), Offset(x1, yb), strokePaint(c.gridStrong, 6));
    canvas.drawLine(Offset(mid, yb - 13), Offset(mid, yb + 13), strokePaint(c.good, 3));
    drawText(canvas, 'K', Offset(mid, yb + 14), color: c.good, size: 13, weight: FontWeight.w800, anchor: Alignment.topCenter);
    final qx = mid + d / 2 * (x1 - mid);
    canvas.drawCircle(Offset(qx, yb), 8, fillPaint(d.abs() < 0.02 ? c.good : c.danger));
    drawText(canvas, 'Q', Offset(qx, yb), color: c.background, size: 11, weight: FontWeight.w800, anchor: Alignment.center);
    final msg = d.abs() < 0.02
        ? tl('Q = K: at equilibrium, both directions run equally fast')
        : d < 0
            ? tl('Q < K: more N₂O₄ splits  →')
            : tl('←  Q > K: more NO₂ pairs up');
    drawText(canvas, msg, Offset(mid, yb - 16), color: c.text, size: 12, weight: FontWeight.w700, anchor: Alignment.bottomCenter);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// "Fe₂O₃" → LaTeX with upright letters and proper subscripts.
String formulaTex(String formula) {
  const sub = '₀₁₂₃₄₅₆₇₈₉';
  return formula.replaceAllMapped(RegExp('[A-Za-z]+|[$sub]+'), (m) {
    final t = m[0]!;
    return sub.contains(t[0]) ? '_{${t.split('').map(sub.indexOf).join()}}' : '\\text{$t}';
  });
}
