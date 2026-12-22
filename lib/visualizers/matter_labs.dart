import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../chem/chemistry.dart';
import '../l10n/tr.dart';
import '../widgets/controls.dart';
import 'chem_draw.dart';
import 'common.dart';

// ───────────────────────────── Heating curve ─────────────────────────────

class HeatingLab extends StatefulWidget {
  const HeatingLab({super.key});

  @override
  State<HeatingLab> createState() => _HeatingLabState();
}

class _HeatingLabState extends State<HeatingLab> with SingleTickerProviderStateMixin {
  double grams = 100, power = 500;

  /// Heat put in so far, as a fraction of the whole journey. The animation and the slider both move it.
  final ValueNotifier<double> fraction = ValueNotifier(0.12);
  double _last = 0;
  late final SimClock clock = SimClock(this)..addListener(_step);

  void _step() {
    final dt = clock.time - _last;
    _last = clock.time;
    if (dt < 0) {
      fraction.value = 0; // restarted
    } else if (dt > 0) {
      // 60 seconds of heating pass in one second here.
      final next = fraction.value + dt * 60 * power / HeatingCurve(grams).total;
      fraction.value = math.min(1, next);
    }
  }

  @override
  void dispose() {
    clock.dispose();
    fraction.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final curve = HeatingCurve(grams);
    const names = ['Ice, warming', 'Melting', 'Water, warming', 'Boiling', 'Steam, warming'];
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _HeatingPainter(curve, fraction, clock, c)),
      toolbar: Row(children: [PlaybackBar(clock: clock), const SizedBox(width: 8), Expanded(child: Text(tl('1 second here = 1 minute of heating')))]),
      controls: [
        ListenableBuilder(
          listenable: fraction,
          builder: (context, _) {
            final q = fraction.value * curve.total;
            final (stage, _, temp) = curve.at(q);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ReadoutBar(items: [
                Readout(tl('Temperature'), fmt(temp, 1), unit: '°C', color: c.danger),
                Readout(tl('Now'), tl(names[stage]), color: c.primary),
                Readout(tl('Heat put in'), fmt(q / 1000, 1), unit: 'kJ', color: c.accent),
                Readout(tl('Heater has run for'), fmt(q / power / 60, 1), unit: 'min'),
              ]),
              const SizedBox(height: 6),
              ParamSlider(symbol: 'Q', label: tl('Heat put in'), value: q / 1000, min: 0, max: curve.total / 1000, unit: 'kJ', color: c.accent,
                  onChanged: (v) {
                    clock.running = false;
                    fraction.value = v * 1000 / curve.total;
                  }),
            ]);
          },
        ),
        ParamSlider(symbol: 'm', label: tl('Mass of ice'), value: grams, min: 50, max: 500, unit: 'g', decimals: 0, color: c.primary,
            onChanged: (v) => setState(() => grams = v)),
        ParamSlider(symbol: 'P', label: tl('Heater power'), value: power, min: 100, max: 2000, unit: 'W', decimals: 0, color: c.danger,
            onChanged: (v) => setState(() => power = v)),
      ],
    );
  }
}

class _HeatingPainter extends CustomPainter {
  _HeatingPainter(this.curve, this.fraction, this.clock, this.c) : super(repaint: Listenable.merge([clock, fraction]));
  final HeatingCurve curve;
  final ValueNotifier<double> fraction;
  final SimClock clock;
  final VizColors c;
  static final _pos = scatter(200, 4);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final q = fraction.value * curve.total;
    final (stage, f, temp) = curve.at(q);
    // How much of the sample is ice, water and steam.
    final ice = stage == 0 ? 1.0 : (stage == 1 ? 1 - f : 0.0);
    final steam = stage == 4 ? 1.0 : (stage == 3 ? f : 0.0);

    // Molecules in a closed box over a flame.
    final box = Rect.fromLTWH(16, 40, w * 0.32, h * 0.62);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), strokePaint(c.axis, 2.2));
    const cols = 6, rows = 8, total = cols * rows;
    final r = math.min(box.width / cols / 2.5, box.height / rows / 3.0);
    final jig = 0.35 + 0.65 * (temp + 20) / 140;
    final nIce = (ice * total).round(), nGas = (steam * total).round();
    final pool = box.bottom - r * 2.1 * rows;
    for (var i = 0; i < total; i++) {
      final col = i % cols, row = i ~/ cols;
      final a = clock.time * 9 * jig + i * 2.4;
      Offset o;
      Color color;
      if (i < nIce) {
        // Fixed places: only a small shake.
        o = Offset(box.center.dx + (col - (cols - 1) / 2) * r * 2.25, box.bottom - r * 1.2 - row * r * 2.1) + Offset(math.sin(a), math.cos(a * 1.3)) * r * 0.22 * jig;
        color = c.primary;
      } else if (i >= total - nGas) {
        // Free: straight lines from wall to wall.
        final s = clock.time * 95 * math.sqrt((temp + 273) / 373);
        o = Offset(box.left + r + bounce(_pos[i] * 500 + s * (0.5 + _pos[i + 50]), box.width - 2 * r),
            box.top + r + bounce(_pos[i + 100] * 500 + s * (0.5 + _pos[i + 150]), box.height - 2 * r));
        color = c.danger;
      } else {
        // Touching, but sliding past each other.
        final drift = clock.time * 14 * jig;
        o = Offset(box.left + r + bounce(_pos[i] * 300 + drift * (0.4 + _pos[i + 50]) * (i.isEven ? 1 : 1.3), box.width - 2 * r),
            box.bottom - r - (box.bottom - pool - r) * ((row + 0.3 * math.sin(a * 0.4)) / rows).clamp(0.0, 1.0) * (1 - steam));
        color = c.secondary;
      }
      drawBall(canvas, o, r, color, c);
    }
    final flame = Offset(box.center.dx, box.bottom + 34);
    for (final (k, color) in [(1.0, c.accent), (0.55, c.danger)]) {
      final hgt = (24 + 3 * math.sin(clock.time * 11)) * k;
      canvas.drawPath(
          Path()
            ..moveTo(flame.dx - 9 * k, flame.dy)
            ..quadraticBezierTo(flame.dx - 9 * k, flame.dy - hgt * 0.5, flame.dx, flame.dy - hgt)
            ..quadraticBezierTo(flame.dx + 9 * k, flame.dy - hgt * 0.5, flame.dx + 9 * k, flame.dy)
            ..close(),
          fillPaint(color.withValues(alpha: 0.85)));
    }
    drawText(canvas, '${fmt(temp, 1)} °C', const Offset(16, 10), color: c.danger, size: 20, weight: FontWeight.w800);
    for (final (i, l) in [(c.primary, tl('solid')), (c.secondary, tl('liquid')), (c.danger, tl('gas'))].indexed) {
      final x = 24.0 + i * w * 0.115;
      canvas.drawCircle(Offset(x, h - 18), 5, fillPaint(l.$1));
      drawText(canvas, l.$2, Offset(x + 9, h - 18), color: c.textDim, size: 12, anchor: Alignment.centerLeft);
    }

    // Temperature against heat.
    final g = Graph(Rect.fromLTRB(w * 0.32 + 66, 26, w - 14, h - 34), xMin: 0, xMax: curve.total / 1000, yMin: -30, yMax: 130);
    g.drawFrame(canvas, c, xLabel: tl('heat put in (kJ)'), yLabel: '°C');
    var x = 0.0;
    final pts = <Offset>[const Offset(0, HeatingCurve.start)];
    final s = curve.stages;
    for (final (i, end) in const [0.0, 0.0, 100.0, 100.0, HeatingCurve.end].indexed) {
      x += s[i] / 1000;
      pts.add(Offset(x, end));
    }
    g.plot(canvas, pts, strokePaint(c.primary.withValues(alpha: 0.35), 3));
    g.plot(canvas, [for (final p in pts) if (p.dx < q / 1000) p, Offset(q / 1000, temp)], strokePaint(c.primary, 3));
    canvas.drawCircle(g.map(q / 1000, temp), 6, fillPaint(c.danger));
    drawText(canvas, tl('melting'), g.map(pts[2].dx, 0) + const Offset(6, 4), color: c.textDim, size: 11);
    drawText(canvas, tl('boiling: temperature stays put'), g.map((pts[3].dx + pts[4].dx) / 2, 100) + const Offset(0, 6), color: c.textDim, size: 11, anchor: Alignment.topCenter);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Ideal gas ─────────────────────────────

class GasLab extends StatefulWidget {
  const GasLab({super.key});

  @override
  State<GasLab> createState() => _GasLabState();
}

class _GasLabState extends State<GasLab> with SingleTickerProviderStateMixin {
  double n = 1, t = 300, v = 24;
  bool real = false;

  /// Distance the particles have travelled, so changing the temperature changes their speed without a jump.
  double path = 0, _last = 0;
  late final SimClock clock = SimClock(this)
    ..addListener(() {
      path += math.max(0, clock.time - _last) * 90 * math.sqrt(t / 300);
      _last = clock.time;
    });

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final p = idealPressure(n, t, v);
    final pr = nitrogenPressure(n, t, v);
    return LabLayout(
      // Hiss: louder at higher pressure, higher-pitched when hot.
      sounds: [SoundSpec(SoundKind.whoosh, (_) => clock.running ? SoundFrame(300 + 1.2 * t, (p / 40).clamp(0.02, 0.6)) : SoundFrame.silent)],
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _GasPainter(this, clock, c)),
      toolbar: Row(children: [PlaybackBar(clock: clock)]),
      readouts: [
        Readout(tl('Pressure P = nRT/V'), fmt(p, 2), unit: 'bar', color: c.primary),
        if (real) Readout(tl('Real nitrogen'), fmt(pr, 2), unit: 'bar', color: c.accent),
        if (real) Readout(tl('Difference'), fmt((pr - p) / p * 100, 1), unit: '%'),
        Readout(tl('Temperature'), fmt(t - 273.15, 0), unit: '°C', color: c.danger),
        Readout(tl('Average speed of N₂'), fmt(math.sqrt(8 * gasR * t / (math.pi * 0.028014)), 0), unit: 'm/s'),
      ],
      controls: [
        ParamSlider(symbol: 'n', label: tl('Amount of gas'), value: n, min: 0.2, max: 3, unit: 'mol', color: c.good, onChanged: (x) => setState(() => n = x)),
        ParamSlider(symbol: 'T', label: tl('Temperature'), value: t, min: 150, max: 600, unit: 'K', decimals: 0, color: c.danger, onChanged: (x) => setState(() => t = x)),
        ParamSlider(symbol: 'V', label: tl('Volume'), value: v, min: 1, max: 40, unit: 'L', color: c.secondary, onChanged: (x) => setState(() => v = x)),
        ToggleRow(
            label: tl('Compare with real nitrogen'),
            subtitle: tl('Van der Waals: molecules take up space and attract each other.'),
            value: real,
            onChanged: (x) => setState(() => real = x)),
      ],
    );
  }
}

class _GasPainter extends CustomPainter {
  _GasPainter(this.s, this.clock, this.c) : super(repaint: clock);
  final _GasLabState s;
  final SimClock clock;
  final VizColors c;
  static final _pos = scatter(400, 21);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Cylinder on its side, with a piston on the right.
    final cyl = Rect.fromLTRB(16, 18, w - 60, h * 0.42);
    final x = cyl.left + cyl.width * (0.04 + 0.96 * s.v / 40);
    final gas = Rect.fromLTRB(cyl.left, cyl.top, x, cyl.bottom);
    final heat = ((s.t - 150) / 450).clamp(0.0, 1.0);
    final color = Color.lerp(c.primary, c.danger, heat)!;
    canvas.drawRect(gas, fillPaint(color.withValues(alpha: 0.10)));
    const r = 4.0;
    final count = (s.n * 30).round();
    for (var i = 0; i < count; i++) {
      final o = Offset(gas.left + r + bounce(_pos[i] * 900 + s.path * (0.4 + 1.2 * _pos[i + 100]), math.max(1, gas.width - 2 * r)),
          gas.top + r + bounce(_pos[i + 200] * 900 + s.path * (0.4 + 1.2 * _pos[i + 300]), gas.height - 2 * r));
      canvas.drawCircle(o, r, fillPaint(color));
    }
    canvas.drawPath(
        Path()
          ..moveTo(cyl.right, cyl.top)
          ..lineTo(cyl.left, cyl.top)
          ..lineTo(cyl.left, cyl.bottom)
          ..lineTo(cyl.right, cyl.bottom),
        strokePaint(c.axis, 2.6));
    canvas.drawRect(Rect.fromLTRB(x, cyl.top + 2, x + 10, cyl.bottom - 2), fillPaint(c.axis));
    canvas.drawRect(Rect.fromLTRB(x + 10, cyl.center.dy - 4, cyl.right + 34, cyl.center.dy + 4), fillPaint(c.axis.withValues(alpha: 0.6)));

    final p = idealPressure(s.n, s.t, s.v);
    final yMax = [5.0, 10.0, 20.0, 50.0, 100.0, 200.0].firstWhere((m) => p < m * 0.85, orElse: () => 200);
    final g = Graph(Rect.fromLTRB(44, h * 0.49, w - 16, h - 24), xMin: 0, xMax: 40, yMin: 0, yMax: yMax);
    g.drawFrame(canvas, c, xLabel: 'V (L)', yLabel: 'P (bar)');
    List<Offset> iso(double Function(double) f) => [for (var i = 0; i <= 390; i++) Offset(1 + i / 10, f(1 + i / 10))];
    g.plot(canvas, iso((v) => idealPressure(1, 300, v)), strokePaint(c.textDim, 1.2), dashed: true);
    g.plot(canvas, iso((v) => idealPressure(s.n, s.t, v)), strokePaint(c.primary, 2.6));
    if (s.real) g.plot(canvas, iso((v) => nitrogenPressure(s.n, s.t, v)), strokePaint(c.accent, 2.2));
    final o = g.map(s.v, p);
    drawDashedLine(canvas, o, Offset(o.dx, g.rect.bottom), strokePaint(c.textDim, 1));
    drawDashedLine(canvas, o, Offset(g.rect.left, o.dy), strokePaint(c.textDim, 1));
    canvas.drawCircle(o, 6, fillPaint(c.primary));
    drawText(canvas, tl('dashed: 1 mol at 300 K'), g.rect.topRight + const Offset(-6, 5), color: c.textDim, size: 11, anchor: Alignment.topRight);
    drawText(canvas, tl('solid: your gas, squeezed or stretched at {0} K', [fmt(s.t, 0)]), g.rect.topRight + const Offset(-6, 20), color: c.primary, size: 11, anchor: Alignment.topRight);
    if (s.real) drawText(canvas, tl('orange: real nitrogen'), g.rect.topRight + const Offset(-6, 35), color: c.accent, size: 11, anchor: Alignment.topRight);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
