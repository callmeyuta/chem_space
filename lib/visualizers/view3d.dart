import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'common.dart';
import '../l10n/tr.dart';

/// A 3D point. World axes: x to the right, y "into" the scene, z up.
class Vec3 {
  const Vec3(this.x, this.y, this.z);
  final double x, y, z;
  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double k) => Vec3(x * k, y * k, z * k);
}

/// Where the camera looks from. Yaw turns around the vertical axis; pitch is the elevation
/// (90° = looking straight down, 0° = level with the ground).
class View3D {
  const View3D(this.yawDeg, this.pitchDeg);
  final double yawDeg, pitchDeg;

  static const top = View3D(0, 90), side = View3D(0, 0), front = View3D(90, 0), angled = View3D(-35, 28);
}

/// Projects world points onto the canvas with a mild perspective.
class Projector {
  Projector(this.view, this.size, {required this.center, required this.radius, double zoom = 1}) {
    yaw = deg2rad(view.yawDeg);
    pitch = deg2rad(view.pitchDeg);
    scale = math.min(size.width, size.height) / (2.3 * radius) * zoom;
    distance = radius * 6;
  }

  final View3D view;
  final Size size;
  final Vec3 center;
  final double radius;
  late final double yaw, pitch, scale, distance;

  /// Screen position, and depth (bigger = further away) for sorting.
  (Offset, double) project(Vec3 p) {
    final q = p - center;
    final x1 = q.x * math.cos(yaw) - q.y * math.sin(yaw);
    final y1 = q.x * math.sin(yaw) + q.y * math.cos(yaw);
    final up = q.z * math.cos(pitch) + y1 * math.sin(pitch);
    final depth = y1 * math.cos(pitch) - q.z * math.sin(pitch);
    final f = distance / (distance + depth);
    return (Offset(size.width / 2 + x1 * scale * f, size.height / 2 - up * scale * f), depth);
  }

  Offset p(Vec3 v) => project(v).$1;

  Path polyline(Iterable<Vec3> pts) {
    final path = Path();
    var first = true;
    for (final v in pts) {
      final o = p(v);
      if (first) {
        path.moveTo(o.dx, o.dy);
        first = false;
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    return path;
  }
}

/// A canvas you can rotate by dragging, with Top / Side / Front / 3D buttons
/// (the buttons also make the views reachable by keyboard and screen readers).
class Orbit3DBox extends StatefulWidget {
  const Orbit3DBox({
    super.key,
    required this.painter,
    required this.semanticLabel,
    this.aspectRatio = 16 / 10,
    this.initial = View3D.angled,
    this.viewNames = const {'3D': View3D.angled, 'Top': View3D.top, 'Side': View3D.side, 'Front': View3D.front},
  });

  final CustomPainter Function(View3D view) painter;
  final String semanticLabel;
  final double aspectRatio;
  final View3D initial;
  final Map<String, View3D> viewNames;

  @override
  State<Orbit3DBox> createState() => _Orbit3DBoxState();
}

class _Orbit3DBoxState extends State<Orbit3DBox> with TickerProviderStateMixin {
  late View3D view = widget.initial;

  /// Turning to a preset view: a strong ease-in-out, since the camera moves across the screen.
  static const _turnCurve = Cubic(0.77, 0, 0.175, 1);
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 350))
    ..addListener(() => setState(() => view = _lerp(_from, _to, _turnCurve.transform(_anim.value))));
  View3D _from = View3D.angled, _to = View3D.angled;

  // How far the camera may tilt. Dragging past a limit gives way less and less (rubber band),
  // and on release the view springs back inside.
  static const _minPitch = -10.0, _maxPitch = 90.0, _stretch = 18.0;

  /// The pitch the finger asks for while dragging; the view shows it with rubber-banding applied.
  double _rawPitch = 0;

  // After a flick the model keeps turning and slows down, like a real object (degrees per second).
  late final Ticker _momentum = createTicker(_tickMomentum);
  Duration _lastTick = Duration.zero;
  double _vYaw = 0, _vPitch = 0;

  bool get _reduceMotion => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static double _rubber(double p) {
    if (p > _maxPitch) return _maxPitch + _stretch * (1 - 1 / ((p - _maxPitch) / (2 * _stretch) + 1));
    if (p < _minPitch) return _minPitch - _stretch * (1 - 1 / ((_minPitch - p) / (2 * _stretch) + 1));
    return p;
  }

  void _stopMotion() {
    _anim.stop();
    if (_momentum.isActive) _momentum.stop();
    _vYaw = _vPitch = 0;
  }

  void _dragStart(DragStartDetails _) {
    _stopMotion();
    _rawPitch = view.pitchDeg;
  }

  void _dragUpdate(DragUpdateDetails d) {
    _rawPitch += d.delta.dy * 0.5;
    setState(() => view = View3D(view.yawDeg - d.delta.dx * 0.5, _rubber(_rawPitch)));
  }

  void _dragEnd(DragEndDetails d) {
    final over = view.pitchDeg < _minPitch || view.pitchDeg > _maxPitch;
    if (_reduceMotion) {
      // No coasting and no spring: settle inside the limits at once.
      if (over) setState(() => view = View3D(view.yawDeg, view.pitchDeg.clamp(_minPitch, _maxPitch)));
      return;
    }
    final v = d.velocity.pixelsPerSecond;
    _vYaw = -v.dx * 0.5;
    _vPitch = over ? 0 : v.dy * 0.5;
    if (_vYaw.abs() < 20 && _vPitch.abs() < 20 && !over) return; // a slow release just stops
    _lastTick = Duration.zero;
    _momentum.start();
  }

  void _tickMomentum(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    if (dt == 0) return;
    final decay = math.exp(-5 * dt); // friction: most of the speed is gone after ~0.5 s
    var pitch = view.pitchDeg + _vPitch * dt;
    final yaw = view.yawDeg + _vYaw * dt;
    _vYaw *= decay;
    final over = pitch < _minPitch ? pitch - _minPitch : (pitch > _maxPitch ? pitch - _maxPitch : 0.0);
    if (over != 0) {
      // Past a limit: a stiff spring pulls the view back, with a little damping so it doesn't wobble.
      _vPitch += (-160 * over - 24 * _vPitch) * dt;
    } else {
      _vPitch *= decay;
    }
    final settled = _vYaw.abs() < 3 && _vPitch.abs() < 3 && over.abs() < 0.3;
    if (settled) pitch = pitch.clamp(_minPitch, _maxPitch);
    setState(() => view = View3D(yaw, pitch));
    if (settled) _stopMotion();
  }

  static View3D _lerp(View3D a, View3D b, double t) {
    // Turn the short way round.
    var dy = (b.yawDeg - a.yawDeg) % 360;
    if (dy > 180) dy -= 360;
    return View3D(a.yawDeg + dy * t, a.pitchDeg + (b.pitchDeg - a.pitchDeg) * t);
  }

  void _goTo(View3D target) {
    _stopMotion();
    if (_reduceMotion) {
      setState(() => view = target);
      return;
    }
    _from = view;
    _to = target;
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    _momentum.dispose();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    String? current;
    for (final e in widget.viewNames.entries) {
      if ((e.value.yawDeg - view.yawDeg).abs() < 0.5 && (e.value.pitchDeg - view.pitchDeg).abs() < 0.5) current = e.key;
    }
    return LayoutBuilder(builder: (context, box) {
      final drawing = Semantics(
        image: true,
        label: tl('{0} Current view: {1}.', [widget.semanticLabel, tl(current ?? 'custom angle')]),
        child: ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(
              aspectRatio: widget.aspectRatio,
              child: ColoredBox(
                color: c.background,
                child: GestureDetector(
                  onPanStart: _dragStart,
                  onPanUpdate: _dragUpdate,
                  onPanEnd: _dragEnd,
                  child: CustomPaint(painter: widget.painter(view), child: const SizedBox.expand()),
                ),
              ),
            ),
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // On phones the lab area has a fixed height: shrink the drawing so the view buttons still fit.
          if (box.hasBoundedHeight) Flexible(child: drawing) else drawing,
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.threed_rotation, size: 18, color: Theme.of(context).colorScheme.primary),
              Text(tl('Drag to rotate:'), style: Theme.of(context).textTheme.bodySmall),
              for (final e in widget.viewNames.entries)
                ChoiceChip(
                  label: Text(tl(e.key)),
                  selected: current == e.key,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => _goTo(e.value),
                ),
            ],
          ),
        ],
      );
    });
  }
}
