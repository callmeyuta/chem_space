import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../l10n/tr.dart';

/// Colours used by every visualizer canvas. Adapts to light / dark mode.
class VizColors {
  const VizColors({
    required this.background,
    required this.grid,
    required this.gridStrong,
    required this.axis,
    required this.text,
    required this.textDim,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.good,
    required this.danger,
  });

  final Color background;
  final Color grid;
  final Color gridStrong;
  final Color axis;
  final Color text;
  final Color textDim;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color good;
  final Color danger;

  static const _dark = VizColors(
    background: Color(0xFF0E1726),
    grid: Color(0xFF1C2840),
    gridStrong: Color(0xFF33456A),
    axis: Color(0xFF7D8FB0),
    text: Color(0xFFE6ECF7),
    textDim: Color(0xFF8C9CB8),
    primary: Color(0xFF4FC3F7),
    secondary: Color(0xFFB388FF),
    accent: Color(0xFFFFB74D),
    good: Color(0xFF69F0AE),
    danger: Color(0xFFFF6E6E),
  );

  static const _light = VizColors(
    background: Color(0xFFF6F8FC),
    grid: Color(0xFFE2E8F0),
    gridStrong: Color(0xFFB8C4D6),
    axis: Color(0xFF64748B),
    text: Color(0xFF0F172A),
    textDim: Color(0xFF64748B),
    primary: Color(0xFF0284C7),
    secondary: Color(0xFF7C3AED),
    accent: Color(0xFFEA580C),
    good: Color(0xFF059669),
    danger: Color(0xFFDC2626),
  );

  static VizColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _dark : _light;
}

/// A simulation clock driven by a [Ticker]. Painters pass it as `repaint`
/// so only the canvas redraws each frame.
class SimClock extends ChangeNotifier {
  SimClock(TickerProvider vsync) {
    // With "reduce motion" switched on (the system setting, or prefers-reduced-motion in the browser)
    // labs open paused: the moving drawing is the lesson, so it stays, but the student starts it.
    runningState.value = !WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    _ticker = vsync.createTicker(_onTick)..start();
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Simulated seconds since the last reset.
  double time = 0;

  /// Playing or paused, on its own so the play/pause button rebuilds only when that changes,
  /// not on every animation frame.
  final ValueNotifier<bool> runningState = ValueNotifier(true);
  bool get running => runningState.value;
  set running(bool v) => runningState.value = v;

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    if (!running) return;
    time += dt;
    notifyListeners();
  }

  void toggle() {
    running = !running;
    notifyListeners();
  }

  void reset() {
    time = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    runningState.dispose();
    super.dispose();
  }
}

/// Maps world coordinates (metres, y pointing up) to canvas pixels using the
/// same scale on both axes, so angles and shapes are not distorted.
class WorldView {
  const WorldView._(this.origin, this.scale);

  /// Fits [world] (left = xMin, top = yMin, right = xMax, bottom = yMax)
  /// into [size], centred.
  factory WorldView.fit(Size size, Rect world, {double padding = 20}) {
    final availW = math.max(1.0, size.width - 2 * padding);
    final availH = math.max(1.0, size.height - 2 * padding);
    final scale = math.min(availW / world.width, availH / world.height);
    final originX = (size.width - world.width * scale) / 2 - world.left * scale;
    final originY = (size.height + world.height * scale) / 2 + world.top * scale;
    return WorldView._(Offset(originX, originY), scale);
  }

  final Offset origin;

  /// Pixels per world unit.
  final double scale;

  Offset toPx(double x, double y) => Offset(origin.dx + x * scale, origin.dy - y * scale);
  Offset p(Offset world) => toPx(world.dx, world.dy);
  Offset toWorld(Offset px) => Offset((px.dx - origin.dx) / scale, (origin.dy - px.dy) / scale);
}

/// A rectangular plot with independent x / y ranges (for time graphs).
class Graph {
  Graph(this.rect, {required this.xMin, required this.xMax, required this.yMin, required this.yMax});

  final Rect rect;
  final double xMin, xMax, yMin, yMax;

  Offset map(double x, double y) => Offset(
        rect.left + (x - xMin) / (xMax - xMin) * rect.width,
        rect.bottom - (y - yMin) / (yMax - yMin) * rect.height,
      );

  void drawFrame(Canvas canvas, VizColors c, {String? xLabel, String? yLabel}) {
    final thin = Paint()..color = c.grid..strokeWidth = 1;
    final strong = Paint()..color = c.gridStrong..strokeWidth = 1.4;
    final xs = niceStep(xMax - xMin, targetTicks: 5);
    final ys = niceStep(yMax - yMin, targetTicks: 4);
    for (var i = (xMin / xs).ceil(); i <= (xMax / xs).floor(); i++) {
      final x = i * xs;
      final px = map(x, yMin).dx;
      canvas.drawLine(Offset(px, rect.top), Offset(px, rect.bottom), i == 0 ? strong : thin);
      drawText(canvas, x.toStringAsFixed(decimalsFor(xs)), Offset(px, rect.bottom + 2),
          color: c.textDim, size: 10, anchor: Alignment.topCenter);
    }
    for (var j = (yMin / ys).ceil(); j <= (yMax / ys).floor(); j++) {
      final y = j * ys;
      final py = map(xMin, y).dy;
      canvas.drawLine(Offset(rect.left, py), Offset(rect.right, py), j == 0 ? strong : thin);
      drawText(canvas, y.toStringAsFixed(decimalsFor(ys)), Offset(rect.left - 4, py),
          color: c.textDim, size: 10, anchor: Alignment.centerRight);
    }
    canvas.drawRect(rect, Paint()
      ..color = c.gridStrong
      ..style = PaintingStyle.stroke);
    if (xLabel != null) {
      drawText(canvas, xLabel, Offset(rect.right - 4, rect.bottom - 3),
          color: c.textDim, size: 11, anchor: Alignment.bottomRight);
    }
    if (yLabel != null) {
      drawText(canvas, yLabel, Offset(rect.left + 5, rect.top + 3), color: c.textDim, size: 11);
    }
  }

  /// Draws a polyline through world points, clipped to the plot area.
  void plot(Canvas canvas, List<Offset> pts, Paint paint, {bool dashed = false}) {
    if (pts.length < 2) return;
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final p = map(pts[i].dx, pts[i].dy);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.save();
    canvas.clipRect(rect.inflate(1));
    dashed ? drawDashedPath(canvas, path, paint) : canvas.drawPath(path, paint);
    canvas.restore();
  }
}

/// Draws the metre grid of a [WorldView] across the whole canvas.
void drawWorldGrid(Canvas canvas, Size size, WorldView vp, VizColors c, {String unit = 'm'}) {
  final topL = vp.toWorld(Offset.zero);
  final br = vp.toWorld(Offset(size.width, size.height));
  final step = niceStep(math.max(br.dx - topL.dx, topL.dy - br.dy), targetTicks: 12);
  final dec = decimalsFor(step);
  final thin = Paint()..color = c.grid..strokeWidth = 1;
  final axis = Paint()..color = c.gridStrong..strokeWidth = 1.6;
  final axisPx = vp.toPx(0, 0);
  final labelY = axisPx.dy.clamp(2.0, size.height - 16);
  final labelX = axisPx.dx.clamp(2.0, size.width - 34);
  for (var i = (topL.dx / step).ceil(); i <= (br.dx / step).floor(); i++) {
    final px = vp.toPx(i * step, 0).dx;
    canvas.drawLine(Offset(px, 0), Offset(px, size.height), i == 0 ? axis : thin);
    if (i != 0) {
      drawText(canvas, (i * step).toStringAsFixed(dec), Offset(px + 2, labelY + 2), color: c.textDim, size: 10);
    }
  }
  for (var j = (br.dy / step).ceil(); j <= (topL.dy / step).floor(); j++) {
    final py = vp.toPx(0, j * step).dy;
    canvas.drawLine(Offset(0, py), Offset(size.width, py), j == 0 ? axis : thin);
    if (j != 0) {
      drawText(canvas, (j * step).toStringAsFixed(dec), Offset(labelX + 3, py - 13), color: c.textDim, size: 10);
    }
  }
  drawText(canvas, tl('grid = {0} {1}', [step.toStringAsFixed(dec), unit]), Offset(size.width - 8, size.height - 6),
      color: c.textDim, size: 10, anchor: Alignment.bottomRight, background: c.background);
}

/// Text helper. [anchor] chooses which point of the text box sits at [at].
void drawText(
  Canvas canvas,
  String text,
  Offset at, {
  required Color color,
  double size = 12,
  FontWeight weight = FontWeight.w500,
  Alignment anchor = Alignment.topLeft,
  Color? background,
  /// Wrap onto more lines (centred) instead of running past this width.
  double? maxWidth,
}) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: TextStyle(color: color, fontSize: size, fontWeight: weight)),
    textDirection: TextDirection.ltr,
    textAlign: maxWidth == null ? TextAlign.start : TextAlign.center,
    textWidthBasis: TextWidthBasis.longestLine,
  )..layout(maxWidth: maxWidth ?? double.infinity);
  final o = at - Offset((anchor.x + 1) / 2 * tp.width, (anchor.y + 1) / 2 * tp.height);
  if (background != null) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 4, o.dy - 2, tp.width + 8, tp.height + 4), const Radius.circular(4)),
      Paint()..color = background.withValues(alpha: 0.85),
    );
  }
  tp.paint(canvas, o);
}

void drawArrow(Canvas canvas, Offset from, Offset to, Color color, {double width = 2.5, double head = 10}) {
  final d = to - from;
  final len = d.distance;
  if (len < 1) return;
  final dir = d / len;
  final h = math.min(head, len * 0.6);
  final base = to - dir * h;
  canvas.drawLine(from, base, Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round);
  final n = Offset(-dir.dy, dir.dx) * (h * 0.55);
  final tip = Path()
    ..moveTo(to.dx, to.dy)
    ..lineTo(base.dx + n.dx, base.dy + n.dy)
    ..lineTo(base.dx - n.dx, base.dy - n.dy)
    ..close();
  canvas.drawPath(tip, Paint()..color = color);
}

void drawDashedLine(Canvas canvas, Offset a, Offset b, Paint paint, {double dash = 6, double gap = 4}) {
  drawDashedPath(canvas, Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy), paint, dash: dash, gap: gap);
}

void drawDashedPath(Canvas canvas, Path path, Paint paint, {double dash = 6, double gap = 4}) {
  final stroke = Paint()
    ..color = paint.color
    ..strokeWidth = paint.strokeWidth
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final metric in path.computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      canvas.drawPath(metric.extractPath(d, math.min(d + dash, metric.length)), stroke);
      d += dash + gap;
    }
  }
}

Paint strokePaint(Color color, [double width = 2]) => Paint()
  ..color = color
  ..strokeWidth = width
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint fillPaint(Color color) => Paint()..color = color;

/// 1, 2 or 5 × 10ⁿ step that gives roughly [targetTicks] ticks over [range].
double niceStep(double range, {int targetTicks = 6}) {
  if (range <= 0 || range.isNaN || range.isInfinite) return 1;
  final raw = range / targetTicks;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final n = raw / mag;
  final nice = n < 1.5 ? 1 : (n < 3 ? 2 : (n < 7 ? 5 : 10));
  return nice * mag;
}

int decimalsFor(double step) => step >= 1 ? 0 : (step >= 0.1 ? 1 : 2);

/// Formats a number, avoiding "-0.00" and showing ∞ for non-finite values.
String fmt(double v, [int decimals = 2]) {
  if (v.isNaN) return '—';
  if (v.isInfinite) return v > 0 ? '∞' : '-∞';
  final s = v.toStringAsFixed(decimals);
  return double.parse(s) == 0 ? 0.toStringAsFixed(decimals) : s;
}

double deg2rad(double d) => d * math.pi / 180;
double rad2deg(double r) => r * 180 / math.pi;
