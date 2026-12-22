import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'backend_stub.dart' if (dart.library.js_interop) 'backend_web.dart' as backend;

/// What a lab sounds like. Each kind is synthesised live, so pitch and loudness follow the motion.
enum SoundKind {
  /// Filtered noise: air rushing past a ball, a cart rolling. Pitch = filter centre.
  whoosh,

  /// A pure sine, like a signal generator feeding an oscilloscope.
  tone,

  /// A square wave: the real sound of PWM switching.
  square,

  /// Sawtooth through a low-pass filter: the hum/whine of a DC motor or servo.
  motor,
}

/// One frame of sound: pitch in Hz and loudness 0–1.
class SoundFrame {
  const SoundFrame(this.freq, this.gain);
  static const silent = SoundFrame(100, 0);
  final double freq;
  final double gain;
}

/// One voice of a lab's sound. [sample] is called every frame with the time step in seconds.
class SoundSpec {
  const SoundSpec(this.kind, this.sample);
  final SoundKind kind;
  final SoundFrame Function(double dt) sample;
}

/// The sound switch shared by every lab. Off by default: classrooms are noisy enough.
final ValueNotifier<bool> soundOn = ValueNotifier(false);

/// Whether this platform can play lab sounds (the web version can).
bool get soundSupported => backend.supported;

/// Must be called from a tap (browsers only allow audio to start after a user gesture).
void toggleSound() {
  if (!soundSupported) return;
  if (!soundOn.value) backend.resume();
  soundOn.value = !soundOn.value;
}

/// A DC motor / servo hum: pitch and loudness rise with [speed] (any unit); [fullSpeed] is the speed that
/// sounds "flat out". A stopped motor is silent.
SoundFrame motorHum(double speed, double fullSpeed, {double low = 70, double high = 420}) {
  final s = (speed.abs() / fullSpeed).clamp(0.0, 1.5);
  if (s < 0.02) return SoundFrame(low, 0);
  return SoundFrame(low + (high - low) * s, 0.15 + 0.85 * s.clamp(0.0, 1.0));
}

/// Measures how fast a value changes (e.g. a joint angle moved by a slider), smoothed so the hum
/// fades out gently when the student lets go.
class RateMeter {
  double? _last;
  double _rate = 0;

  /// Returns the smoothed rate of change in units per second.
  double update(double value, double dt) {
    final last = _last;
    _last = value;
    if (last == null || dt <= 0) return _rate;
    final raw = (value - last) / dt;
    // Rise quickly, decay over ~0.15 s.
    final k = raw.abs() > _rate.abs() ? 0.6 : (dt / 0.15).clamp(0.0, 1.0);
    _rate += (raw - _rate) * k;
    return _rate;
  }
}

/// Plays [specs] while sound is on and this widget is on screen.
class SoundDriver extends StatefulWidget {
  const SoundDriver({super.key, required this.specs, required this.child});
  final List<SoundSpec> specs;
  final Widget child;

  @override
  State<SoundDriver> createState() => _SoundDriverState();
}

class _SoundDriverState extends State<SoundDriver> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  List<backend.Voice> _voices = [];

  @override
  void initState() {
    super.initState();
    soundOn.addListener(_sync);
    _sync();
  }

  void _sync() {
    final on = soundOn.value && soundSupported && widget.specs.isNotEmpty;
    if (on && _voices.isEmpty) {
      _voices = [for (final s in widget.specs) backend.Voice(s.kind)];
      _last = Duration.zero;
      if (!_ticker.isActive) _ticker.start();
    } else if (!on && _voices.isNotEmpty) {
      _stop();
    }
  }

  void _stop() {
    for (final v in _voices) {
      v.stop();
    }
    _voices = [];
    if (_ticker.isActive) _ticker.stop();
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    // The lab may have rebuilt with a different number of voices (e.g. "add a second wave").
    if (_voices.length != widget.specs.length) {
      _stop();
      _sync();
      return;
    }
    for (var i = 0; i < _voices.length; i++) {
      final f = widget.specs[i].sample(dt);
      _voices[i].set(f.freq.clamp(20.0, 8000.0), f.gain.isFinite ? f.gain.clamp(0.0, 1.0) : 0);
    }
  }

  @override
  void dispose() {
    soundOn.removeListener(_sync);
    _stop();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

@visibleForTesting
bool get debugSoundBackendIsStub => !backend.supported;
