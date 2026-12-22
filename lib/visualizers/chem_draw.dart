import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../chem/elements.dart';
import 'common.dart';

/// A shaded ball for an atom, with its symbol when there is room.
void drawAtom(Canvas canvas, Offset at, double r, String symbol, VizColors c, {bool label = true, double alpha = 1}) {
  drawBall(canvas, at, r, atomColor(symbol), c, alpha: alpha);
  if (label && r >= 7) {
    drawText(canvas, symbol, at,
        color: onAtom(symbol).withValues(alpha: alpha), size: math.min(r * 1.0, 18), weight: FontWeight.w800, anchor: Alignment.center);
  }
}

void drawBall(Canvas canvas, Offset at, double r, Color color, VizColors c, {double alpha = 1}) {
  canvas.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(center: const Alignment(-0.4, -0.45), radius: 1.1, colors: [
          Color.lerp(color, Colors.white, 0.45)!.withValues(alpha: alpha),
          color.withValues(alpha: alpha),
          Color.lerp(color, Colors.black, 0.35)!.withValues(alpha: alpha),
        ], stops: const [0, 0.5, 1]).createShader(Rect.fromCircle(center: at, radius: r)));
  // A thin rim keeps white hydrogen visible on a light page.
  canvas.drawCircle(at, r, strokePaint(c.axis.withValues(alpha: 0.6 * alpha), 0.8));
}

/// Atoms of one molecule, placed in units of an atom radius.
class MoleculeSketch {
  const MoleculeSketch(this.atoms);
  final List<(String, double, double)> atoms;

  Map<String, int> get count {
    final m = <String, int>{};
    for (final a in atoms) {
      m[a.$1] = (m[a.$1] ?? 0) + 1;
    }
    return m;
  }

  double get width => atoms.map((a) => a.$2.abs()).reduce(math.max) * 2 + 2;
  double get height => atoms.map((a) => a.$3.abs()).reduce(math.max) * 2 + 2;

  void draw(Canvas canvas, Offset at, double r, VizColors c, {bool labels = true}) {
    for (final a in atoms) {
      drawAtom(canvas, at + Offset(a.$2 * r, a.$3 * r), a.$1 == 'H' ? r * 0.72 : r, a.$1, c, label: labels);
    }
  }
}

const molH2 = MoleculeSketch([('H', -0.6, 0), ('H', 0.6, 0)]);
const molO2 = MoleculeSketch([('O', -0.8, 0), ('O', 0.8, 0)]);
const molN2 = MoleculeSketch([('N', -0.75, 0), ('N', 0.75, 0)]);
const molH2O = MoleculeSketch([('H', -1.05, 0.75), ('H', 1.05, 0.75), ('O', 0, -0.1)]);
const molNH3 = MoleculeSketch([('H', -1.15, 0.6), ('H', 1.15, 0.6), ('N', 0, -0.2), ('H', 0, 1.0)]);
const molCH4 = MoleculeSketch([('H', 0, -1.3), ('H', -1.25, 0.4), ('H', 1.25, 0.4), ('C', 0, 0), ('H', 0.1, 1.1)]);
const molCO2 = MoleculeSketch([('O', -1.6, 0), ('O', 1.6, 0), ('C', 0, 0)]);
const molFe = MoleculeSketch([('Fe', 0, 0)]);
const molFe2O3 = MoleculeSketch([('O', -1.7, 0.5), ('O', 1.7, 0.5), ('Fe', -0.95, -0.45), ('Fe', 0.95, -0.45), ('O', 0, 0.6)]);
const molMg = MoleculeSketch([('Mg', 0, 0)]);
const molMgO = MoleculeSketch([('Mg', -0.8, 0), ('O', 0.8, 0)]);
const molC3H8 = MoleculeSketch([
  ('H', -1.6, -1.2), ('H', -1.6, 1.2), ('H', -2.7, 0), ('H', 0, -1.3), ('H', 0, 1.3), //
  ('H', 1.6, -1.2), ('H', 1.6, 1.2), ('H', 2.7, 0), ('C', -1.5, 0), ('C', 1.5, 0), ('C', 0, 0),
]);

/// A glass beaker filled to [level] (0–1) with [liquid].
void drawBeaker(Canvas canvas, Rect r, double level, Color liquid, VizColors c) {
  final top = r.bottom - r.height * level;
  final inner = RRect.fromRectAndCorners(Rect.fromLTRB(r.left + 2, top, r.right - 2, r.bottom - 2),
      bottomLeft: const Radius.circular(10), bottomRight: const Radius.circular(10));
  canvas.drawRRect(inner, fillPaint(liquid));
  canvas.drawLine(Offset(r.left + 2, top), Offset(r.right - 2, top), strokePaint(c.axis.withValues(alpha: 0.5), 1.2));
  final glass = Path()
    ..moveTo(r.left - 6, r.top)
    ..lineTo(r.left, r.top + 6)
    ..lineTo(r.left, r.bottom - 10)
    ..quadraticBezierTo(r.left, r.bottom, r.left + 10, r.bottom)
    ..lineTo(r.right - 10, r.bottom)
    ..quadraticBezierTo(r.right, r.bottom, r.right, r.bottom - 10)
    ..lineTo(r.right, r.top + 6)
    ..lineTo(r.right + 6, r.top);
  canvas.drawPath(glass, strokePaint(c.axis, 2.4));
}

/// Bounces a straight-line path inside 0..[span]: where a particle is after travelling [s].
double bounce(double s, double span) {
  if (span <= 0) return 0;
  final m = s % (2 * span);
  return m <= span ? m : 2 * span - m;
}

/// Repeatable "random" numbers for particle positions.
List<double> scatter(int count, int seed) {
  final r = math.Random(seed);
  return List.generate(count, (_) => r.nextDouble());
}

String sci(double v, [int digits = 1]) {
  if (v == 0) return '0';
  if (!v.isFinite) return '∞';
  final e = v.toStringAsExponential(digits).split('e');
  const sup = {'-': '⁻', '0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴', '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹'};
  return '${e[0]} × 10${e[1].replaceAll('+', '').split('').map((x) => sup[x]).join()}';
}
