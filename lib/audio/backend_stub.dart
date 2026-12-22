import 'sound.dart';

/// Desktop/mobile builds and tests: no lab sounds (the web version has them).
const bool supported = false;

void resume() {}

class Voice {
  Voice(SoundKind kind);
  void set(double freq, double gain) {}
  void stop() {}
}
