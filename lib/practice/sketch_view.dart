import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'question.dart';

/// Draws a [Sketch]: two axes with labels and its curves. Dashed grey curves show
/// "before"; solid coloured ones show the answer being offered.
class SketchView extends StatelessWidget {
  const SketchView(this.sketch, {super.key, this.height = 120, this.semanticLabel});
  final Sketch sketch;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: semanticLabel ?? '${sketch.yLabel} / ${sketch.xLabel}',
      image: true,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _SketchPainter(
            sketch,
            axis: scheme.onSurfaceVariant,
            line: scheme.primary,
            before: scheme.outline,
            text: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _SketchPainter extends CustomPainter {
  _SketchPainter(this.s, {required this.axis, required this.line, required this.before, required this.text});
  final Sketch s;
  final Color axis, line, before, text;

  @override
  void paint(Canvas canvas, Size size) {
    var xMax = s.xMax ?? 0, yMin = s.yMin ?? 0, yMax = s.yMax ?? 0;
    if (s.xMax == null || s.yMax == null) {
      for (final c in s.curves) {
        for (final p in c.points) {
          xMax = math.max(xMax, p.x);
          yMax = math.max(yMax, p.y * 1.08);
          yMin = math.min(yMin, p.y * 1.08);
        }
      }
    }
    if (xMax <= 0) xMax = 1;
    if (yMax - yMin <= 0) yMax = yMin + 1;

    const left = 18.0, bottom = 16.0, top = 6.0, right = 6.0;
    final plot = Rect.fromLTRB(left, top, size.width - right, size.height - bottom);
    Offset at(math.Point<double> p) => Offset(
          plot.left + plot.width * (p.x / xMax),
          plot.bottom - plot.height * ((p.y - yMin) / (yMax - yMin)),
        );

    final axisPaint = Paint()
      ..color = axis
      ..strokeWidth = 1.2;
    final zeroY = at(const math.Point(0, 0)).dy.clamp(plot.top, plot.bottom);
    canvas.drawLine(Offset(plot.left, plot.top), Offset(plot.left, plot.bottom), axisPaint);
    canvas.drawLine(Offset(plot.left, zeroY), Offset(plot.right, zeroY), axisPaint);

    void label(String t, Offset o, {bool vertical = false}) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(color: text, fontSize: 10)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: vertical ? plot.height : plot.width);
      if (vertical) {
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.rotate(-math.pi / 2);
        tp.paint(canvas, Offset(-tp.width / 2, 0));
        canvas.restore();
      } else {
        tp.paint(canvas, Offset(o.dx - tp.width, o.dy));
      }
    }

    label(s.xLabel, Offset(plot.right, plot.bottom + 2));
    if (s.yLabel.length <= 3) {
      // Short symbols (I, τ, KE) stay upright at the top of the axis: turned sideways, "I" looks like a dash.
      final tp = TextPainter(
        text: TextSpan(text: s.yLabel, style: TextStyle(color: text, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(math.max(0, (left - tp.width) / 2), plot.top));
    } else {
      label(s.yLabel, Offset(1, plot.center.dy), vertical: true);
    }

    canvas.save();
    canvas.clipRect(plot.inflate(2));
    for (final c in s.curves) {
      if (c.points.length < 2) continue;
      final paint = Paint()
        ..color = c.dashed ? before : (c.highlight ? line : before)
        ..strokeWidth = c.dashed ? 1.6 : 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = Path()..moveTo(at(c.points.first).dx, at(c.points.first).dy);
      for (final p in c.points.skip(1)) {
        final o = at(p);
        path.lineTo(o.dx, o.dy);
      }
      if (c.dashed) {
        for (final m in path.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 9) {
            canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), paint);
          }
        }
      } else {
        canvas.drawPath(path, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SketchPainter old) => old.s != s || old.line != line;
}
