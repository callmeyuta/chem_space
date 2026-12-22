import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'sound.dart';

/// Browser sound through the Web Audio API: no plugin and no extra setup.
const bool supported = true;

web.AudioContext? _ctx;
web.GainNode? _master;
web.AudioBuffer? _noise;

web.AudioContext get _context {
  final ctx = _ctx ??= web.AudioContext();
  if (_master == null) {
    _master = ctx.createGain()..gain.value = 0.5;
    _master!.connect(ctx.destination);
  }
  return ctx;
}

void resume() => _context.resume();

web.AudioBuffer _noiseBuffer(web.AudioContext ctx) {
  if (_noise != null) return _noise!;
  final n = (ctx.sampleRate * 2).round();
  final buf = ctx.createBuffer(1, n, ctx.sampleRate);
  final rnd = math.Random(7);
  final data = Float32List(n);
  for (var i = 0; i < n; i++) {
    data[i] = rnd.nextDouble() * 2 - 1;
  }
  buf.copyToChannel(data.toJS, 0);
  return _noise = buf;
}

class Voice {
  Voice(this.kind) {
    final ctx = _context;
    _gain = ctx.createGain()..gain.value = 0;
    _gain.connect(_master!);
    _filter = ctx.createBiquadFilter();
    switch (kind) {
      case SoundKind.whoosh:
        _filter.type = 'bandpass';
        _filter.Q.value = 1.2;
        final src = ctx.createBufferSource()
          ..buffer = _noiseBuffer(ctx)
          ..loop = true;
        src.connect(_filter);
        src.start();
        _source = src;
        _volume = 0.9;
      case SoundKind.tone:
        final osc = ctx.createOscillator()..type = 'sine';
        osc.connect(_filter);
        _filter.type = 'allpass';
        osc.start();
        _osc = osc;
        _volume = 0.35;
      case SoundKind.square:
        final osc = ctx.createOscillator()..type = 'square';
        osc.connect(_filter);
        _filter.type = 'lowpass';
        _filter.frequency.value = 3000;
        osc.start();
        _osc = osc;
        _volume = 0.12;
      case SoundKind.motor:
        final osc = ctx.createOscillator()..type = 'sawtooth';
        osc.connect(_filter);
        _filter.type = 'lowpass';
        _filter.Q.value = 4;
        osc.start();
        _osc = osc;
        _volume = 0.25;
    }
    _filter.connect(_gain);
  }

  final SoundKind kind;
  late final web.GainNode _gain;
  late final web.BiquadFilterNode _filter;
  web.OscillatorNode? _osc;
  web.AudioBufferSourceNode? _source;
  double _volume = 0.3;

  void set(double freq, double gain) {
    final ctx = _context;
    final now = ctx.currentTime;
    // Short time constants smooth the changes, so there are no clicks between frames.
    _osc?.frequency.setTargetAtTime(freq, now, 0.03);
    if (kind == SoundKind.whoosh) _filter.frequency.setTargetAtTime(freq, now, 0.04);
    if (kind == SoundKind.motor) _filter.frequency.setTargetAtTime(freq * 4, now, 0.04);
    _gain.gain.setTargetAtTime(gain * _volume, now, 0.04);
  }

  void stop() {
    final now = _context.currentTime;
    _gain.gain.setTargetAtTime(0, now, 0.03);
    _osc?.stop(now + 0.2);
    _source?.stop(now + 0.2);
  }
}
