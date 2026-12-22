import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../chem/chemistry.dart';
import '../l10n/tr.dart';
import '../widgets/controls.dart';
import 'chem_draw.dart';
import 'common.dart';

/// Universal-indicator colour for a pH.
Color phColor(double ph) {
  const stops = <(double, Color)>[
    (0, Color(0xFFDC2626)), (3, Color(0xFFF97316)), (5, Color(0xFFFACC15)), (7, Color(0xFF22C55E)), //
    (9, Color(0xFF0EA5A4)), (11, Color(0xFF2563EB)), (14, Color(0xFF6D28D9)),
  ];
  final x = ph.clamp(0.0, 14.0);
  for (var i = 1; i < stops.length; i++) {
    if (x <= stops[i].$1) {
      return Color.lerp(stops[i - 1].$2, stops[i].$2, (x - stops[i - 1].$1) / (stops[i].$1 - stops[i - 1].$1))!;
    }
  }
  return stops.last.$2;
}

// ───────────────────────────── pH ─────────────────────────────

class PhLab extends StatefulWidget {
  const PhLab({super.key});

  @override
  State<PhLab> createState() => _PhLabState();
}

class _PhLabState extends State<PhLab> {
  Solute solute = Solute.hcl;
  double logC = -2; // log₁₀ of the concentration

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final conc = math.pow(10, logC).toDouble();
    final ph = phOf(solute, conc);
    final h = math.pow(10, -ph).toDouble();
    final ions = solute.k == null ? 100.0 : 100 * (solute.isAcid ? solute.k! / (solute.k! + h) : solute.k! / (solute.k! + kw / h));
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _PhPainter(solute, conc, ph, ions, c)),
      toolbar: Wrap(spacing: 8, runSpacing: 4, children: [
        OutlinedButton.icon(
            onPressed: logC <= -8 ? null : () => setState(() => logC = math.max(-8, logC - 1)),
            icon: const Icon(Icons.water_drop_outlined),
            label: Text(tl('Dilute 10 times'))),
        OutlinedButton(onPressed: logC >= 0 ? null : () => setState(() => logC = math.min(0, logC + 1)), child: Text(tl('Make 10 times more concentrated'))),
      ]),
      readouts: [
        Readout('pH', fmt(ph, 2), color: phColor(ph)),
        Readout('[H⁺]', sci(h), unit: 'mol/L', color: c.danger),
        Readout('[OH⁻]', sci(kw / h), unit: 'mol/L', color: c.primary),
        Readout(tl('Concentration c'), sci(conc), unit: 'mol/L'),
        Readout(tl('Split into ions'), fmt(ions, ions < 10 ? 1 : 0), unit: '%', color: c.secondary),
      ],
      controls: [
        Text(tl('Dissolved in the water')),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final s in Solute.values)
            ChoiceChip(label: Text('${s.fullName} ${s.formula}'), selected: s == solute, onSelected: (_) => setState(() => solute = s)),
        ]),
        ParamSlider(symbol: r'\log c', label: tl('Concentration, as a power of ten'), value: logC, min: -8, max: 0, color: c.accent,
            onChanged: (v) => setState(() => logC = v)),
      ],
    );
  }
}

class _PhPainter extends CustomPainter {
  _PhPainter(this.s, this.conc, this.ph, this.ions, this.c);
  final Solute s;
  final double conc, ph, ions;
  final VizColors c;

  static const _things = [
    (1.0, 'stomach acid'), (2.4, 'lemon juice'), (5.0, 'black coffee'), (6.6, 'milk'), (7.4, 'blood'), //
    (8.3, 'baking soda'), (10.0, 'soap'), (12.5, 'bleach'),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Beaker with indicator.
    final b = Rect.fromLTRB(28, h * 0.14, w * 0.40, h * 0.62);
    drawBeaker(canvas, b, 0.78, phColor(ph).withValues(alpha: 0.75), c);
    drawText(canvas, 'pH ${fmt(ph, 2)}', Offset(b.center.dx, b.center.dy + 14), color: Colors.white, size: 26, weight: FontWeight.w900, anchor: Alignment.center,
        background: const Color(0xFF0F172A));
    drawText(canvas, s.formula, Offset(b.center.dx, 10), color: c.text, size: 17, weight: FontWeight.w800, anchor: Alignment.topCenter);

    final x0 = w * 0.47;
    drawText(canvas, tl('out of 50 dissolved molecules, about {0} split up', [(ions / 2).round()]), Offset(x0, 14), color: c.text, size: 12, weight: FontWeight.w700);
    final split = (ions / 2).round();
    final cell = math.min((w - x0 - 16) / 10, (h * 0.30) / 5);
    for (var i = 0; i < 50; i++) {
      final o = Offset(x0 + cell * (i % 10 + 0.5), 36 + cell * (i ~/ 10 + 0.5));
      if (i < split) {
        canvas.drawCircle(o - Offset(cell * 0.2, 0), cell * 0.15, fillPaint(s.isAcid ? c.danger : c.primary));
        canvas.drawCircle(o + Offset(cell * 0.22, 0), cell * 0.18, strokePaint(c.textDim, 1.4));
      } else {
        canvas.drawCircle(o, cell * 0.28, fillPaint(c.gridStrong));
      }
    }

    // [H⁺] and [OH⁻] on a scale of powers of ten.
    final bars = Rect.fromLTRB(x0 + 40, h * 0.45, w - 16, h * 0.62);
    for (final (i, item) in [('H⁺', -ph, c.danger), ('OH⁻', ph - 14, c.primary)].indexed) {
      final y = bars.top + bars.height * (0.25 + 0.5 * i);
      final f = ((item.$2 + 14.5) / 15).clamp(0.01, 1.0);
      canvas.drawRect(Rect.fromLTWH(bars.left, y - 9, bars.width, 18), fillPaint(c.grid));
      canvas.drawRect(Rect.fromLTWH(bars.left, y - 9, bars.width * f, 18), fillPaint(item.$3));
      drawText(canvas, item.$1, Offset(bars.left - 6, y), color: item.$3, size: 13, weight: FontWeight.w800, anchor: Alignment.centerRight);
    }
    drawText(canvas, tl('each step right = 10 times more'), Offset(bars.right, bars.bottom + 2), color: c.textDim, size: 10, anchor: Alignment.topRight);

    // The pH scale, 0 to 14.
    final strip = Rect.fromLTRB(24, h * 0.76, w - 24, h * 0.76 + 24);
    final step = strip.width / 14;
    canvas.drawRRect(RRect.fromRectAndRadius(strip, const Radius.circular(6)),
        Paint()..shader = LinearGradient(colors: [for (var i = 0; i <= 14; i++) phColor(i.toDouble())]).createShader(strip));
    for (var i = 0; i <= 14; i++) {
      drawText(canvas, '$i', Offset(strip.left + step * i, strip.center.dy), color: Colors.white, size: 11, weight: FontWeight.w800,
          anchor: i == 0 ? const Alignment(-1.6, 0) : (i == 14 ? const Alignment(1.6, 0) : Alignment.center));
    }
    for (final (i, t) in _things.indexed) {
      final x = strip.left + step * t.$1, y = strip.bottom + (i.isEven ? 6 : 22);
      canvas.drawLine(Offset(x, strip.bottom), Offset(x, y), strokePaint(c.gridStrong, 1));
      drawText(canvas, tl(t.$2), Offset(x, y), color: c.textDim, size: 11, anchor: Alignment.topCenter);
    }
    final mx = strip.left + step * ph.clamp(0.0, 14.0);
    canvas.drawPath(
        Path()
          ..moveTo(mx, strip.top - 1)
          ..lineTo(mx - 8, strip.top - 14)
          ..lineTo(mx + 8, strip.top - 14)
          ..close(),
        fillPaint(c.text));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Titration ─────────────────────────────

/// How well an indicator suits a titration.
enum IndicatorFit {
  good('works well here'),
  usable('usable, but not ideal'),
  wrong('changes at the wrong time');

  const IndicatorFit(this.text);
  final String text;
}

enum Indicator {
  methylOrange('Methyl orange', 3.1, 4.4, Color(0xFFEF4444), Color(0xFFFACC15)),
  bromothymol('Bromothymol blue', 6.0, 7.6, Color(0xFFEAB308), Color(0xFF2563EB)),
  phenolphthalein('Phenolphthalein', 8.2, 10.0, Color(0x22CBD5E1), Color(0xFFEC4899));

  const Indicator(this.label, this.from, this.to, this.acid, this.base);
  final String label;
  final double from, to;
  final Color acid, base;

  /// Good when the whole colour change happens within ±2 % of the equivalence volume,
  /// usable when only part of it does.
  IndicatorFit fit(Titration t) {
    final before = t.ph(t.equivalence * 0.98), after = t.ph(t.equivalence * 1.02);
    if (from >= before && to <= after) return IndicatorFit.good;
    return to >= before && from <= after ? IndicatorFit.usable : IndicatorFit.wrong;
  }

  Color at(double ph) => Color.lerp(acid, base, ((ph - from) / (to - from)).clamp(0.0, 1.0))!;
}

class TitrationLab extends StatefulWidget {
  const TitrationLab({super.key});

  @override
  State<TitrationLab> createState() => _TitrationLabState();
}

class _TitrationLabState extends State<TitrationLab> {
  bool weak = true;
  double ca = 0.1, va = 25, cb = 0.1, vb = 0;
  Indicator indicator = Indicator.phenolphthalein;

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final t = Titration(weak: weak, ca: ca, va: va, cb: cb);
    final ph = t.ph(vb), eq = t.equivalence, phEq = t.ph(eq);
    final ratio = vb / eq;
    final fit = indicator.fit(t);
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _TitrationPainter(t, vb, ph, indicator, c)),
      toolbar: Wrap(spacing: 8, runSpacing: 4, children: [
        for (final d in const [0.1, 1.0, 5.0])
          OutlinedButton(
              onPressed: vb >= 50 ? null : () => setState(() => vb = math.min(50, (vb * 10 + d * 10).round() / 10)), child: Text(tl('+ {0} mL', [fmt(d, d < 1 ? 1 : 0)]))),
        TextButton(onPressed: () => setState(() => vb = 0), child: Text(tl('Start again'))),
      ]),
      readouts: [
        Readout(tl('pH in the flask'), fmt(ph, 2), color: c.primary),
        Readout(tl('Equivalence volume'), fmt(eq, 1), unit: 'mL', color: c.good),
        Readout(tl('pH at equivalence'), fmt(phEq, 2), color: c.good),
        Readout(tl('Acid neutralised'), fmt(math.min(1, ratio) * 100, 0), unit: '%'),
        Readout(tl('This indicator'), tl(fit.text), color: switch (fit) { IndicatorFit.good => c.good, IndicatorFit.usable => c.accent, IndicatorFit.wrong => c.danger }),
      ],
      controls: [
        ChoiceRow<bool>(label: tl('Acid in the flask'), value: weak, options: {false: 'HCl (${tl('strong')})', true: 'CH₃COOH (${tl('weak')})'},
            onChanged: (v) => setState(() => weak = v)),
        ParamSlider(symbol: 'V_b', label: tl('NaOH added'), value: vb, min: 0, max: 50, unit: 'mL', color: c.accent, onChanged: (v) => setState(() => vb = v)),
        ParamSlider(symbol: 'c_a', label: tl('Acid concentration'), value: ca, min: 0.02, max: 0.2, unit: 'mol/L', decimals: 2, color: c.danger,
            onChanged: (v) => setState(() => ca = v)),
        ParamSlider(symbol: 'V_a', label: tl('Acid volume'), value: va, min: 10, max: 50, unit: 'mL', decimals: 0, color: c.secondary,
            onChanged: (v) => setState(() => va = v)),
        ParamSlider(symbol: 'c_b', label: tl('NaOH concentration'), value: cb, min: 0.05, max: 0.2, unit: 'mol/L', decimals: 2, color: c.primary,
            onChanged: (v) => setState(() => cb = v)),
        const SizedBox(height: 4),
        Text(tl('Indicator')),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final i in Indicator.values)
            ChoiceChip(label: Text(tl(i.label)), selected: i == indicator, onSelected: (_) => setState(() => indicator = i)),
        ]),
      ],
    );
  }
}

class _TitrationPainter extends CustomPainter {
  _TitrationPainter(this.t, this.vb, this.ph, this.ind, this.c);
  final Titration t;
  final double vb, ph;
  final Indicator ind;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final cx = w * 0.17;

    // Burette, emptying as the base goes in.
    final tube = Rect.fromLTRB(cx - 11, 14, cx + 11, h * 0.48);
    final level = tube.top + tube.height * vb / 50;
    canvas.drawRect(Rect.fromLTRB(tube.left, level, tube.right, tube.bottom), fillPaint(c.primary.withValues(alpha: 0.35)));
    canvas.drawRect(tube, strokePaint(c.axis, 2));
    for (var i = 1; i < 5; i++) {
      final y = tube.top + tube.height * i / 5;
      canvas.drawLine(Offset(tube.right - 7, y), Offset(tube.right, y), strokePaint(c.axis, 1));
      drawText(canvas, '${i * 10}', Offset(tube.right + 5, y), color: c.textDim, size: 10, anchor: Alignment.centerLeft);
    }
    canvas.drawRect(Rect.fromLTRB(cx - 18, tube.bottom + 2, cx + 18, tube.bottom + 8), fillPaint(c.axis));
    canvas.drawLine(Offset(cx, tube.bottom), Offset(cx, tube.bottom + 22), strokePaint(c.axis, 4));
    drawText(canvas, 'NaOH', Offset(tube.left - 6, tube.top + 8), color: c.primary, size: 12, weight: FontWeight.w800, anchor: Alignment.centerRight);

    // Conical flask.
    final top = h * 0.57, bottom = h * 0.93, half = w * 0.125;
    Offset wall(double y, int side) {
      final f = ((y - top - h * 0.05) / (bottom - top - h * 0.05)).clamp(0.0, 1.0);
      return Offset(cx + side * (16 + (half - 16) * f), y);
    }

    final fill = bottom - (bottom - top) * (0.32 + 0.38 * (t.va + vb) / 100);
    final liquid = Path()..moveTo(wall(fill, -1).dx, fill);
    for (final y in [fill, bottom]) {
      liquid.lineTo(wall(y, -1).dx, y);
    }
    for (final y in [bottom, fill]) {
      liquid.lineTo(wall(y, 1).dx, y);
    }
    canvas.drawPath(liquid..close(), fillPaint(c.primary.withValues(alpha: 0.08)));
    final shade = ind.at(ph);
    canvas.drawPath(liquid, fillPaint(shade.withValues(alpha: shade.a * 0.75)));
    canvas.drawPath(
        Path()
          ..moveTo(cx - 20, top)
          ..lineTo(cx - 16, top + 4)
          ..lineTo(cx - 16, top + h * 0.05)
          ..lineTo(cx - half, bottom)
          ..lineTo(cx + half, bottom)
          ..lineTo(cx + 16, top + h * 0.05)
          ..lineTo(cx + 16, top + 4)
          ..lineTo(cx + 20, top),
        strokePaint(c.axis, 2.4));
    drawText(canvas, tl(ind.label), Offset(cx, h - 4), color: c.textDim, size: 11, anchor: Alignment.bottomCenter);

    // Titration curve.
    final g = Graph(Rect.fromLTRB(w * 0.34 + 34, 16, w - 14, h - 24), xMin: 0, xMax: 50, yMin: 0, yMax: 14);
    final band = Rect.fromLTRB(g.rect.left, g.map(0, ind.to).dy, g.rect.right, g.map(0, ind.from).dy);
    canvas.drawRect(band, Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [
      ind.acid.withValues(alpha: 0.35),
      ind.base.withValues(alpha: 0.35),
    ]).createShader(band));
    g.drawFrame(canvas, c, xLabel: tl('NaOH added (mL)'), yLabel: 'pH');
    drawText(canvas, tl('indicator changes colour here'), Offset(band.left + 26, band.center.dy), color: c.textDim, size: 11, anchor: Alignment.centerLeft);
    final all = [for (var i = 0; i <= 500; i++) Offset(i / 10, t.ph(i / 10))];
    g.plot(canvas, all, strokePaint(c.primary.withValues(alpha: 0.28), 2.6));
    g.plot(canvas, [for (final p in all) if (p.dx <= vb) p], strokePaint(c.primary, 3));
    final eq = t.equivalence;
    if (eq <= 50) {
      final o = g.map(eq, t.ph(eq));
      drawDashedLine(canvas, Offset(o.dx, g.rect.top), Offset(o.dx, g.rect.bottom), strokePaint(c.good, 1.2));
      canvas.drawCircle(o, 4.5, strokePaint(c.good, 2));
      final right = eq < 32;
      drawText(canvas, tl('equivalence'), Offset(o.dx + (right ? 5 : -5), g.rect.bottom - 26), color: c.good, size: 11, weight: FontWeight.w700,
          anchor: right ? Alignment.bottomLeft : Alignment.bottomRight);
    }
    if (t.weak && eq / 2 <= 50) {
      final o = g.map(eq / 2, t.ph(eq / 2));
      canvas.drawCircle(o, 3.5, fillPaint(c.secondary));
      drawText(canvas, 'pH = pKₐ', o + const Offset(4, 6), color: c.secondary, size: 11, weight: FontWeight.w700);
    }
    canvas.drawCircle(g.map(vb, ph), 6, fillPaint(c.accent));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Galvanic cell ─────────────────────────────

class CellLab extends StatefulWidget {
  const CellLab({super.key});

  @override
  State<CellLab> createState() => _CellLabState();
}

class _CellLabState extends State<CellLab> with SingleTickerProviderStateMixin {
  Metal left = Metal.zn, right = Metal.cu;
  double logL = 0, logR = 0;
  late final SimClock clock = SimClock(this);

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final cell = GalvanicCell(left, math.pow(10, logL).toDouble(), right, math.pow(10, logR).toDouble());
    final dead = cell.voltage < 0.0005;
    Widget metals(String label, Metal value, ValueChanged<Metal> pick) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label),
          const SizedBox(height: 4),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in Metal.values) ChoiceChip(label: Text(m.symbol), tooltip: tl(m.fullName), selected: m == value, onSelected: (_) => setState(() => pick(m))),
          ]),
        ]);
    return LabLayout(
      // The higher the voltage, the higher the note.
      sounds: [SoundSpec(SoundKind.tone, (_) => clock.running && !dead ? SoundFrame(140 + 180 * cell.voltage, 0.25) : SoundFrame.silent)],
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _CellPainter(cell, dead, clock, c)),
      toolbar: Row(children: [PlaybackBar(clock: clock)]),
      readouts: [
        Readout(tl('Cell voltage E'), fmt(cell.voltage, 3), unit: 'V', color: c.accent),
        Readout(tl('Standard voltage E°'), fmt(cell.standard, 2), unit: 'V'),
        Readout(tl('Anode (dissolves)'), dead ? '—' : cell.anode.fullName, color: c.danger),
        Readout(tl('Cathode (metal grows)'), dead ? '—' : cell.cathode.fullName, color: c.good),
        Readout('ΔG', fmt(cell.deltaG, 0), unit: 'kJ/mol'),
      ],
      controls: [
        metals(tl('Left metal'), left, (m) => left = m),
        ParamSlider(symbol: r'\log c_L', label: tl('{0} concentration, power of ten', [left.ion]), value: logL, min: -4, max: 0, color: c.primary,
            onChanged: (v) => setState(() => logL = v)),
        const SizedBox(height: 6),
        metals(tl('Right metal'), right, (m) => right = m),
        ParamSlider(symbol: r'\log c_R', label: tl('{0} concentration, power of ten', [right.ion]), value: logR, min: -4, max: 0, color: c.secondary,
            onChanged: (v) => setState(() => logR = v)),
      ],
    );
  }
}

class _CellPainter extends CustomPainter {
  _CellPainter(this.cell, this.dead, this.clock, this.c) : super(repaint: clock);
  final GalvanicCell cell;
  final bool dead;
  final SimClock clock;
  final VizColors c;

  static const _metal = {
    Metal.mg: Color(0xFFB8C0CC), Metal.al: Color(0xFFCBD5E1), Metal.zn: Color(0xFF94A3B8), Metal.fe: Color(0xFF78716C), //
    Metal.ni: Color(0xFFA8A29E), Metal.cu: Color(0xFFC2703D), Metal.ag: Color(0xFFE2E8F0),
  };
  // Only copper, nickel and iron(II) solutions have a colour.
  static const _solution = {Metal.cu: Color(0xFF3B82F6), Metal.ni: Color(0xFF22C55E), Metal.fe: Color(0xFF84CC16)};

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bl = Rect.fromLTRB(w * 0.09, h * 0.42, w * 0.40, h * 0.86);
    final br = Rect.fromLTRB(w * 0.60, h * 0.42, w * 0.91, h * 0.86);
    final wireY = h * 0.13;

    void half(Rect b, Metal m, double conc, bool isLeft) {
      final tint = _solution[m];
      final strength = (log10(conc) + 4) / 4;
      drawBeaker(canvas, b, 0.76, tint == null ? c.primary.withValues(alpha: 0.10) : tint.withValues(alpha: 0.12 + 0.45 * strength), c);
      final anode = isLeft == cell.leftIsAnode;
      final color = dead ? c.textDim : (anode ? c.danger : c.good);
      final ex = b.center.dx + (isLeft ? -b.width * 0.16 : b.width * 0.16);
      // The anode is eaten thinner, the cathode grows thicker.
      final wear = dead ? 0.0 : 3 * (0.5 - 0.5 * math.cos(math.min(clock.time / 20, 1) * math.pi));
      final hw = 13 + (anode ? -wear : wear);
      final rod = Rect.fromLTRB(ex - hw, h * 0.32, ex + hw, b.bottom - 22);
      canvas.drawLine(Offset(ex, wireY), Offset(ex, h * 0.32), strokePaint(c.axis, 3));
      canvas.drawRRect(RRect.fromRectAndRadius(rod, const Radius.circular(3)), fillPaint(_metal[m]!));
      canvas.drawRRect(RRect.fromRectAndRadius(rod, const Radius.circular(3)), strokePaint(c.axis, 1.4));
      drawText(canvas, m.symbol, Offset(ex, h * 0.37), color: const Color(0xFF0F172A), size: 15, weight: FontWeight.w900, anchor: Alignment.center);
      // Ions leaving the anode or arriving at the cathode.
      if (!dead) {
        final dir = isLeft ? 1.0 : -1.0;
        for (var i = 0; i < 4; i++) {
          final f = (clock.time * 0.28 + i / 4) % 1.0;
          final d = anode ? f : 1 - f;
          final o = Offset(ex + dir * (hw + 6 + d * b.width * 0.38), h * 0.60 + i * h * 0.055 + math.sin(clock.time * 2 + i) * 2);
          canvas.drawCircle(o, 9, fillPaint(color.withValues(alpha: 0.85 * math.min(1, 6 * math.min(f, 1 - f)))));
          drawText(canvas, '+', o, color: c.background, size: 12, weight: FontWeight.w900, anchor: Alignment.center);
        }
      }
      drawText(canvas, dead ? tl('no reaction') : (anode ? tl('ANODE: oxidation') : tl('CATHODE: reduction')), Offset(b.center.dx, b.bottom + 6), color: color, size: 12, weight: FontWeight.w800, anchor: Alignment.topCenter);
      final e = m.charge == 1 ? 'e⁻' : '${m.charge} e⁻';
      drawText(canvas, anode ? '${m.symbol} → ${m.ion} + $e' : '${m.ion} + $e → ${m.symbol}', Offset(b.center.dx, b.bottom + 23), color: c.text, size: 13, weight: FontWeight.w700, anchor: Alignment.topCenter);
    }

    // Salt bridge first, so the glass is drawn over its ends.
    final bridge = Path()
      ..moveTo(bl.right - 24, h * 0.66)
      ..lineTo(bl.right - 24, h * 0.40)
      ..quadraticBezierTo(bl.right - 24, h * 0.33, bl.right, h * 0.33)
      ..lineTo(br.left, h * 0.33)
      ..quadraticBezierTo(br.left + 24, h * 0.33, br.left + 24, h * 0.40)
      ..lineTo(br.left + 24, h * 0.66);
    canvas.drawPath(bridge, strokePaint(c.axis, 17)..strokeCap = StrokeCap.butt);
    canvas.drawPath(bridge, strokePaint(c.background, 13)..strokeCap = StrokeCap.butt);
    canvas.drawPath(bridge, strokePaint(c.secondary.withValues(alpha: 0.25), 13)..strokeCap = StrokeCap.butt);
    drawText(canvas, tl('salt bridge'), Offset(w / 2, h * 0.33 + 14), color: c.secondary, size: 11, anchor: Alignment.topCenter);
    half(bl, cell.left, cell.cLeft, true);
    half(br, cell.right, cell.cRight, false);

    // Wire, voltmeter and electrons.
    final xl = bl.center.dx - bl.width * 0.16, xr = br.center.dx + br.width * 0.16;
    canvas.drawLine(Offset(xl, wireY), Offset(xr, wireY), strokePaint(c.axis, 3));
    if (!dead) {
      const n = 14;
      for (var i = 0; i < n; i++) {
        var f = (i / n + clock.time * (0.03 + 0.05 * cell.voltage)) % 1.0;
        if (!cell.leftIsAnode) f = 1 - f;
        canvas.drawCircle(Offset(xl + (xr - xl) * f, wireY), 5, fillPaint(c.primary));
      }
      final dir = cell.leftIsAnode ? 1.0 : -1.0;
      for (final x in [w * 0.32, w * 0.68]) {
        drawArrow(canvas, Offset(x - 16 * dir, wireY + 16), Offset(x + 16 * dir, wireY + 16), c.primary);
        drawText(canvas, 'e⁻', Offset(x, wireY + 21), color: c.primary, size: 13, weight: FontWeight.w800, anchor: Alignment.topCenter);
      }
    }
    final meter = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w / 2, wireY), width: 104, height: 44), const Radius.circular(10));
    canvas.drawRRect(meter, fillPaint(c.background));
    canvas.drawRRect(meter, strokePaint(c.axis, 2.4));
    drawText(canvas, '${fmt(cell.voltage, 2)} V', Offset(w / 2, wireY), color: c.accent, size: 21, weight: FontWeight.w900, anchor: Alignment.center);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
