import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';

import '../chem/chemistry.dart';
import '../chem/elements.dart';
import '../l10n/tr.dart';
import '../widgets/controls.dart';
import 'chem_draw.dart';
import 'common.dart';
import 'view3d.dart';

// ───────────────────────────── Build an atom ─────────────────────────────

class AtomLab extends StatefulWidget {
  const AtomLab({super.key});

  @override
  State<AtomLab> createState() => _AtomLabState();
}

class _AtomLabState extends State<AtomLab> with SingleTickerProviderStateMixin {
  int p = 6, n = 6, e = 6;
  late final SimClock clock = SimClock(this);

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final el = elements[p - 1];
    final stable = el.stable.contains(p + n);
    final q = p - e;
    return LabLayout(
      canvas: CanvasBox(aspectRatio: 4 / 3, painter: _AtomPainter(p, n, e, clock, c)),
      toolbar: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        PlaybackBar(clock: clock),
        OutlinedButton(onPressed: q == 0 ? null : () => setState(() => e = p), child: Text(tl('Make it neutral'))),
        OutlinedButton(
            onPressed: stable ? null : () => setState(() => n = el.stable.reduce((a, b) => (a - p - n).abs() <= (b - p - n).abs() ? a : b) - p),
            child: Text(tl('Nearest stable isotope'))),
      ]),
      readouts: [
        Readout(tl('Element'), el.name, color: c.danger),
        Readout(tl('Mass number A = Z + N'), '${p + n}'),
        Readout(tl('Charge'), q == 0 ? tl('0 (neutral atom)') : tl('{0} ({1})', [chargeText(q), q > 0 ? tl('positive ion') : tl('negative ion')]),
            color: q == 0 ? c.good : c.accent),
        Readout(tl('Nucleus'), stable ? tl('stable') : tl('unstable'), color: stable ? c.good : c.danger),
        Readout(tl('Outer-shell electrons'), '${e == 0 ? 0 : electronShells(e).last}', color: c.primary),
      ],
      controls: [
        ParamSlider(symbol: 'Z', label: tl('Protons'), value: p.toDouble(), min: 1, max: 20, decimals: 0, color: c.danger,
            onChanged: (v) => setState(() => p = v.round())),
        ParamSlider(symbol: 'N', label: tl('Neutrons'), value: n.toDouble(), min: 0, max: 28, decimals: 0, color: c.textDim,
            onChanged: (v) => setState(() => n = v.round())),
        ParamSlider(symbol: 'e', label: tl('Electrons'), value: e.toDouble(), min: 0, max: 20, decimals: 0, color: c.primary,
            onChanged: (v) => setState(() => e = v.round())),
      ],
    );
  }
}

class _AtomPainter extends CustomPainter {
  _AtomPainter(this.p, this.n, this.e, this.clock, this.c) : super(repaint: clock);
  final int p, n, e;
  final SimClock clock;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.56, size.height / 2);
    final rMax = math.min(size.height / 2 - 16, size.width * 0.42);
    final shells = electronShells(e);

    // Nucleus: a tight spiral, protons spread evenly among the neutrons.
    final total = p + n;
    final ball = rMax * 0.042;
    var protonsDrawn = 0;
    for (var i = total - 1; i >= 0; i--) {
      final a = i * 2.39996, r = ball * 1.25 * math.sqrt(i.toDouble());
      final isProton = ((total - i) * p / total).floor() > protonsDrawn;
      if (isProton) protonsDrawn++;
      drawBall(canvas, center + Offset(math.cos(a), math.sin(a)) * r, ball, isProton ? c.danger : const Color(0xFF94A3B8), c);
    }

    const room = [2, 8, 8, 2];
    for (final (i, count) in shells.indexed) {
      final r = rMax * (0.42 + 0.19 * i);
      final outer = i == shells.length - 1;
      canvas.drawCircle(center, r, strokePaint(outer ? c.primary.withValues(alpha: 0.55) : c.gridStrong, outer ? 1.8 : 1.2));
      for (var k = 0; k < count; k++) {
        final a = 2 * math.pi * k / count + clock.time * (0.9 - 0.17 * i) * (i.isEven ? 1 : -1);
        final o = center + Offset(math.cos(a), math.sin(a)) * r;
        canvas.drawCircle(o, 9, fillPaint(c.primary.withValues(alpha: 0.2)));
        canvas.drawCircle(o, 5, fillPaint(c.primary));
      }
      drawText(canvas, '$count/${room[i]}', center + Offset(0, r), color: outer ? c.primary : c.textDim, size: 11, anchor: Alignment.center, background: c.background);
    }

    // Nuclide symbol, as in a textbook: mass number on top, atomic number below, charge on the right.
    final el = elements[p - 1];
    const x = 16.0, y = 14.0;
    drawText(canvas, '${p + n}', const Offset(x + 24, y + 4), color: c.text, size: 16, weight: FontWeight.w700, anchor: Alignment.topRight);
    drawText(canvas, '$p', const Offset(x + 24, y + 30), color: c.danger, size: 16, weight: FontWeight.w700, anchor: Alignment.topRight);
    drawText(canvas, el.symbol, const Offset(x + 28, y), color: c.text, size: 40, weight: FontWeight.w800);
    drawText(canvas, chargeText(p - e), Offset(x + 34 + (el.symbol.length == 1 ? 26 : 50), y), color: c.accent, size: 18, weight: FontWeight.w800);
    drawText(canvas, el.name, const Offset(x, y + 56), color: c.textDim, size: 13);
    final legend = [(c.danger, tl('proton +')), (const Color(0xFF94A3B8), tl('neutron')), (c.primary, tl('electron −'))];
    for (final (i, l) in legend.indexed) {
      final ly = size.height - 58 + i * 18.0;
      canvas.drawCircle(Offset(22, ly), 5, fillPaint(l.$1));
      drawText(canvas, l.$2, Offset(34, ly), color: c.textDim, size: 12, anchor: Alignment.centerLeft);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Molecule shapes (VSEPR) ─────────────────────────────

/// A real molecule for each number of bonds and lone pairs.
class VseprShape {
  const VseprShape(this.name, this.example, this.center, this.outer, this.angles, this.polar, [this.angle]);
  final String name, example, center, outer, angles;
  final bool polar;

  /// Measured bond angle, for the shapes where one angle is enough to draw it.
  final double? angle;

  static const all = <(int, int), VseprShape>{
    (2, 0): VseprShape('Linear', 'CO₂', 'C', 'O', '180°', false),
    (3, 0): VseprShape('Trigonal planar', 'BF₃', 'B', 'F', '120°', false),
    (2, 1): VseprShape('Bent', 'SO₂', 'S', 'O', '119°', true, 119),
    (4, 0): VseprShape('Tetrahedral', 'CH₄', 'C', 'H', '109.5°', false),
    (3, 1): VseprShape('Trigonal pyramidal', 'NH₃', 'N', 'H', '107°', true, 107),
    (2, 2): VseprShape('Bent', 'H₂O', 'O', 'H', '104.5°', true, 104.5),
    (5, 0): VseprShape('Trigonal bipyramidal', 'PCl₅', 'P', 'Cl', '90° and 120°', false),
    (4, 1): VseprShape('Seesaw', 'SF₄', 'S', 'F', 'about 88° and 102°', true),
    (3, 2): VseprShape('T-shaped', 'ClF₃', 'Cl', 'F', '87.5°', true),
    (2, 3): VseprShape('Linear', 'XeF₂', 'Xe', 'F', '180°', false),
    (6, 0): VseprShape('Octahedral', 'SF₆', 'S', 'F', '90°', false),
    (5, 1): VseprShape('Square pyramidal', 'BrF₅', 'Br', 'F', 'about 85° and 90°', true),
    (4, 2): VseprShape('Square planar', 'XeF₄', 'Xe', 'F', '90°', false),
  };

  static int maxLone(int bonds) => const {2: 3, 3: 2, 4: 2, 5: 1, 6: 0}[bonds]!;
}

Vec3 _dir(double polarDeg, double aroundDeg) {
  final a = deg2rad(polarDeg), b = deg2rad(aroundDeg);
  return Vec3(math.sin(a) * math.cos(b), math.sin(a) * math.sin(b), math.cos(a));
}

/// Unit directions of the bonds and the lone pairs around the central atom.
(List<Vec3> bonds, List<Vec3> lone) vseprDirections(int bonds, int lone) {
  final angle = VseprShape.all[(bonds, lone)]?.angle;
  switch ((bonds, lone)) {
    case (2, 1) || (2, 2):
      return (
        [_dir(180 - angle! / 2, 0), _dir(180 - angle / 2, 180)],
        lone == 1 ? [_dir(0, 0)] : [_dir(55, 90), _dir(55, 270)],
      );
    case (3, 1):
      // Three equal bonds with angle θ between them lean α away from the axis: sin²α = ⅔(1 − cos θ).
      final lean = rad2deg(math.asin(math.sqrt(2 / 3 * (1 - math.cos(deg2rad(angle!))))));
      return ([for (final k in [0, 120, 240]) _dir(180 - lean, k + 30.0)], [_dir(0, 0)]);
    // Measured shapes: every bond leans a little away from the lone pairs.
    case (4, 1):
      return ([_dir(90, 129.2), _dir(90, 230.8), _dir(3.5, 180), _dir(176.5, 180)], [_dir(90, 0)]);
    case (3, 2):
      return ([_dir(90, 240), _dir(2.5, 240), _dir(177.5, 240)], [_dir(90, 0), _dir(90, 120)]);
    case (5, 1):
      return ([_dir(180, 0), for (final k in [0, 90, 180, 270]) _dir(95, k.toDouble())], [_dir(0, 0)]);
  }
  final flat = [for (final k in [0, 120, 240]) _dir(90, k.toDouble())];
  final sites = switch (bonds + lone) {
    2 => [_dir(90, 0), _dir(90, 180)],
    3 => flat,
    4 => [_dir(0, 0), for (final k in [0, 120, 240]) _dir(109.47, k + 30.0)],
    // Lone pairs take the roomy middle places first.
    5 => [...flat, _dir(0, 0), _dir(180, 0)],
    _ => [_dir(0, 0), _dir(180, 0), for (final k in [0, 90, 180, 270]) _dir(90, k.toDouble())],
  };
  return (sites.sublist(lone), sites.sublist(0, lone));
}

class ShapeLab extends StatefulWidget {
  const ShapeLab({super.key});

  @override
  State<ShapeLab> createState() => _ShapeLabState();
}

class _ShapeLabState extends State<ShapeLab> {
  int bonds = 2, lone = 2;

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final s = VseprShape.all[(bonds, lone)]!;
    final maxLone = VseprShape.maxLone(bonds);
    return LabLayout(
      canvas: Orbit3DBox(
        aspectRatio: 4 / 3,
        initial: const View3D(-25, 12),
        viewNames: const {'3D': View3D(-25, 12), 'Top': View3D.top, 'Side': View3D.side, 'Front': View3D.front},
        semanticLabel: tl('{0}: {1} bonds and {2} lone pairs around the central atom make a {3} shape.', [s.example, bonds, lone, s.name]),
        painter: (v) => _ShapePainter(bonds, lone, s, v, c),
      ),
      readouts: [
        Readout(tl('Shape'), tl(s.name), color: c.primary),
        Readout(tl('Real example'), s.example),
        Readout(tl('Bond angle'), tl(s.angles), color: c.accent),
        Readout(tl('Electron domains'), '${bonds + lone}'),
        Readout(tl('Molecule is'), s.polar ? tl('polar') : tl('non-polar'), color: s.polar ? c.secondary : c.good),
      ],
      controls: [
        ParamSlider(symbol: 'X', label: tl('Atoms bonded to the centre'), value: bonds.toDouble(), min: 2, max: 6, decimals: 0, color: c.primary,
            onChanged: (v) => setState(() {
                  bonds = v.round();
                  lone = math.min(lone, VseprShape.maxLone(bonds));
                })),
        if (maxLone > 0)
          ParamSlider(symbol: 'E', label: tl('Lone pairs on the centre'), value: lone.toDouble(), min: 0, max: maxLone.toDouble(), decimals: 0,
              color: c.secondary, onChanged: (v) => setState(() => lone = v.round()))
        else
          Text(tl('With six bonds there is no room left for a lone pair.')),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final k in const [(2, 0), (3, 0), (4, 0), (3, 1), (2, 2), (5, 0), (6, 0)])
            ChoiceChip(
              label: Text(VseprShape.all[k]!.example),
              selected: (bonds, lone) == k,
              onSelected: (_) => setState(() {
                bonds = k.$1;
                lone = k.$2;
              }),
            ),
        ]),
      ],
    );
  }
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.bonds, this.lone, this.s, this.view, this.c);
  final int bonds, lone;
  final VseprShape s;
  final View3D view;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final pr = Projector(view, size, center: const Vec3(0, 0, 0), radius: 1.35);
    final (b, l) = vseprDirections(bonds, lone);
    final o = pr.p(const Vec3(0, 0, 0));
    final items = <(double depth, void Function() draw)>[];
    final rc = pr.scale * 0.3, ro = pr.scale * (s.outer == 'H' ? 0.2 : 0.26);

    for (final d in b) {
      final (px, depth) = pr.project(d);
      items.add((
        depth,
        () {
          canvas.drawLine(o, px, strokePaint(c.axis, pr.scale * 0.09));
          drawAtom(canvas, px, ro * (1 - depth * 0.12), s.outer, c);
        }
      ));
    }
    for (final d in l) {
      final (px, depth) = pr.project(d * 0.62);
      items.add((
        depth,
        () {
          final v = px - o;
          final len = math.max(v.distance, rc * 0.4);
          canvas.save();
          canvas.translate(o.dx + v.dx * 0.75, o.dy + v.dy * 0.75);
          canvas.rotate(math.atan2(v.dy, v.dx));
          final lobe = Rect.fromCenter(center: Offset.zero, width: len * 1.25 + rc * 0.5, height: rc * 1.9);
          canvas.drawOval(lobe, fillPaint(c.secondary.withValues(alpha: 0.32)));
          canvas.drawOval(lobe, strokePaint(c.secondary, 1.5));
          canvas.restore();
          final n = v.distance < 1 ? const Offset(1, 0) : Offset(-v.dy, v.dx) / v.distance;
          final mid = o + v * 1.0;
          canvas.drawCircle(mid + n * 6, 3.5, fillPaint(c.secondary));
          canvas.drawCircle(mid - n * 6, 3.5, fillPaint(c.secondary));
        }
      ));
    }
    items.add((0, () => drawAtom(canvas, o, rc, s.center, c)));
    items.sort((x, y) => y.$1.compareTo(x.$1)); // far things first
    for (final i in items) {
      i.$2();
    }

    // Arc between the first two bonds that aren't opposite each other.
    outer:
    for (var i = 0; i < b.length; i++) {
      for (var j = i + 1; j < b.length; j++) {
        final dot = b[i].x * b[j].x + b[i].y * b[j].y + b[i].z * b[j].z;
        if (dot < -0.98) continue;
        final w = math.acos(dot.clamp(-1.0, 1.0));
        Vec3 at(double f) => (b[i] * math.sin((1 - f) * w) + b[j] * math.sin(f * w)) * (0.55 / math.sin(w));
        canvas.drawPath(pr.polyline([for (var k = 0; k <= 24; k++) at(k / 24)]), strokePaint(c.accent, 2.2));
        drawText(canvas, '${fmt(rad2deg(w), 1)}°', pr.p(at(0.5) * 1.35), color: c.accent, size: 14, weight: FontWeight.w800, anchor: Alignment.center, background: c.background);
        break outer;
      }
    }
    drawText(canvas, '${s.example} · ${tl(s.name)}', const Offset(14, 12), color: c.text, size: 16, weight: FontWeight.w800);
    if (lone > 0) drawText(canvas, tl('purple = lone pairs'), const Offset(14, 34), color: c.secondary, size: 12);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ───────────────────────────── Hydrogen orbitals ─────────────────────────────

/// Points scattered so that they are densest where the electron is most likely to be found.
(List<Vec3> plus, List<Vec3> minus) orbitalCloud(Orbital o, double z, {int count = 3500, int seed = 7}) {
  final rnd = math.Random(seed);
  const n = 600;
  final rMax = o.extent * 1.5 / z;
  final cumulative = <double>[0];
  for (var i = 1; i <= n; i++) {
    final r = rMax * i / n, f = r * o.radial(r, z);
    cumulative.add(cumulative.last + f * f);
  }
  final plus = <Vec3>[], minus = <Vec3>[];
  while (plus.length + minus.length < count) {
    // A random direction, kept with a chance equal to the angular probability there.
    final ct = 2 * rnd.nextDouble() - 1, ph = 2 * math.pi * rnd.nextDouble(), st = math.sqrt(1 - ct * ct);
    final x = st * math.cos(ph), y = st * math.sin(ph);
    final a = o.angular(x, y, ct);
    if (rnd.nextDouble() > a * a) continue;
    // A random distance from the radial probability.
    final u = rnd.nextDouble() * cumulative.last;
    var lo = 0, hi = n;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      cumulative[mid] < u ? lo = mid : hi = mid;
    }
    final r = rMax * (lo + rnd.nextDouble()) / n;
    (a * o.radial(r, z) >= 0 ? plus : minus).add(Vec3(x * r, y * r, ct * r));
  }
  return (plus, minus);
}

class OrbitalLab extends StatefulWidget {
  const OrbitalLab({super.key});

  @override
  State<OrbitalLab> createState() => _OrbitalLabState();
}

class _OrbitalLabState extends State<OrbitalLab> {
  Orbital orbital = Orbital.p2;
  double z = 1;
  bool slice = false;
  late (List<Vec3>, List<Vec3>) cloud = orbitalCloud(orbital, z);

  void _update(VoidCallback f) => setState(() {
        f();
        cloud = orbitalCloud(orbital, z, count: slice ? 14000 : 3500);
      });

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    var peak = 0.0, best = 0.0;
    for (var i = 1; i <= 1000; i++) {
      final r = orbital.extent * 1.5 / z * i / 1000, f = math.pow(r * orbital.radial(r, z), 2).toDouble();
      if (f > best) {
        best = f;
        peak = r;
      }
    }
    return LabLayout(
      canvas: Orbit3DBox(
        aspectRatio: 4 / 3,
        semanticLabel: tl('Cloud of dots showing where the electron of a {0} orbital is likely to be, with a graph of its distance from the nucleus.', [orbital.label]),
        painter: (v) => _OrbitalPainter(orbital, z, cloud, slice, v, c),
      ),
      readouts: [
        Readout(tl('Energy'), fmt(orbital.energy(z), 2), unit: 'eV', color: c.accent),
        Readout(tl('Most likely distance'), fmt(peak, 2), unit: 'a₀', color: c.good),
        Readout(tl('Radial nodes n − l − 1'), '${orbital.radialNodes}'),
        Readout(tl('Angular nodes l'), '${orbital.l}'),
      ],
      controls: [
        Text(tl('Orbital')),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final o in Orbital.values)
            ChoiceChip(label: Text(o.label), selected: o == orbital, onSelected: (_) => _update(() => orbital = o)),
        ]),
        ParamSlider(symbol: 'Z', label: tl('Charge of the nucleus'), value: z, min: 1, max: 4, decimals: 0, color: c.danger,
            onChanged: (v) => _update(() => z = v)),
        ToggleRow(
            label: tl('Cut a thin slice through the middle'),
            subtitle: tl('Shows the empty rings (nodes) hidden inside the cloud.'),
            value: slice,
            onChanged: (v) => _update(() => slice = v)),
      ],
    );
  }
}

class _OrbitalPainter extends CustomPainter {
  _OrbitalPainter(this.o, this.z, this.cloud, this.slice, this.view, this.c);
  final Orbital o;
  final double z;
  final (List<Vec3>, List<Vec3>) cloud;
  final bool slice;
  final View3D view;
  final VizColors c;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Size(size.width, size.height * 0.72);
    final pr = Projector(view, area, center: const Vec3(0, 0, 0), radius: o.extent);
    // Axes.
    final a = o.extent;
    for (final (v, name) in [(Vec3(a, 0, 0), 'x'), (Vec3(0, a, 0), 'y'), (Vec3(0, 0, a), 'z')]) {
      canvas.drawLine(pr.p(v * -1), pr.p(v), strokePaint(c.gridStrong, 1));
      drawText(canvas, name, pr.p(v * 1.06), color: c.textDim, size: 12, anchor: Alignment.center);
    }
    final keep = slice ? o.extent * 0.1 : double.infinity;
    for (final (pts, color) in [(cloud.$1, c.primary), (cloud.$2, c.accent)]) {
      canvas.drawPoints(
          PointMode.points,
          [for (final v in pts) if (v.y.abs() < keep) pr.p(v)],
          Paint()
            ..color = color.withValues(alpha: slice ? 0.9 : 0.5)
            ..strokeWidth = slice ? 3 : 2.2
            ..strokeCap = StrokeCap.round);
    }
    canvas.drawCircle(pr.p(const Vec3(0, 0, 0)), 3.5, fillPaint(c.danger));
    drawText(canvas, tl('{0} orbital', [o.label]), const Offset(14, 12), color: c.text, size: 16, weight: FontWeight.w800);
    drawText(canvas, tl('blue: ψ positive'), const Offset(14, 34), color: c.primary, size: 12);
    drawText(canvas, tl('orange: ψ negative'), const Offset(14, 50), color: c.accent, size: 12);

    // Radial probability r²R².
    final g = Graph(Rect.fromLTWH(34, size.height * 0.75, size.width - 50, size.height * 0.25 - 22), xMin: 0, xMax: o.extent, yMin: 0, yMax: 1.12);
    final pts = [for (var i = 0; i <= 300; i++) Offset(o.extent * i / 300, math.pow(o.extent * i / 300 * o.radial(o.extent * i / 300, z), 2).toDouble())];
    final top = pts.map((p) => p.dy).reduce(math.max);
    canvas.drawRect(g.rect, strokePaint(c.gridStrong, 1));
    final step = niceStep(o.extent, targetTicks: 6);
    for (var x = 0.0; x <= o.extent; x += step) {
      drawText(canvas, fmt(x, decimalsFor(step)), g.map(x, 0) + const Offset(0, 2), color: c.textDim, size: 10, anchor: Alignment.topCenter);
    }
    g.plot(canvas, [for (final p in pts) Offset(p.dx, p.dy / top)], strokePaint(c.good, 2.4));
    drawText(canvas, tl('chance of finding the electron at distance r'), g.rect.topRight + const Offset(-6, 3), color: c.good, size: 11, anchor: Alignment.topRight);
    drawText(canvas, 'r (a₀)', g.rect.bottomRight + const Offset(-4, -3), color: c.textDim, size: 11, anchor: Alignment.bottomRight);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
