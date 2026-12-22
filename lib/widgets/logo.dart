import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The Chem Space mark: a round-bottomed flask that is also a ringed planet.
class ChemSpaceLogo extends StatelessWidget {
  const ChemSpaceLogo({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _LogoPainter(scheme.primary, scheme.tertiary)));
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.glass, this.ring);
  final Color glass, ring;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.scale(s);
    final line = Paint()
      ..color = glass
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    const body = Offset(50, 60);
    void halfRing(double start) {
      canvas.save();
      canvas.translate(body.dx, body.dy);
      canvas.rotate(-0.35);
      canvas.drawArc(Rect.fromCenter(center: Offset.zero, width: 92, height: 26), start, math.pi, false, Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round);
      canvas.restore();
    }

    halfRing(math.pi); // the far side, behind the flask
    canvas.drawArc(Rect.fromCircle(center: body, radius: 24), 0, math.pi, true, Paint()..color = glass);
    canvas.drawPath(
        Path()
          ..moveTo(42, 10)
          ..lineTo(42, 34)
          ..arcToPoint(const Offset(58, 34), radius: const Radius.circular(27), largeArc: true, clockwise: false)
          ..lineTo(58, 10)
          ..moveTo(37, 10)
          ..lineTo(63, 10),
        line);
    halfRing(0); // the near side, in front
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.glass != glass || old.ring != ring;
}
