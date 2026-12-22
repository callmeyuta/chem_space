import 'dart:math' as math;

/// Gas constant, J/(mol·K).
const gasR = 8.314;

/// Gas constant in L·bar/(mol·K), for gas-law sums with litres.
const gasRBar = 0.08314;

/// Faraday constant, C/mol.
const faraday = 96485.0;

/// Ionic product of water at 25 °C.
const kw = 1e-14;

double log10(num x) => math.log(x) / math.ln10;

// ───────────────────────────── Acids and bases ─────────────────────────────

enum Solute {
  hcl('HCl', 'Hydrochloric acid', true, null),
  acetic('CH₃COOH', 'Ethanoic (acetic) acid', true, 1.8e-5),
  naoh('NaOH', 'Sodium hydroxide', false, null),
  ammonia('NH₃', 'Ammonia', false, 1.8e-5);

  const Solute(this.formula, this.fullName, this.isAcid, this.k);
  final String formula, fullName;
  final bool isAcid;

  /// Kₐ (acids) or K_b (bases); null = strong, fully split into ions.
  final double? k;
}

/// pH from the balance of charges, solved exactly (so it is right even for very dilute solutions, where
/// water's own ions matter). [strongNet] = strong base − strong acid in mol/L.
double solvePh({double strongNet = 0, double weakAcid = 0, double ka = 1, double weakBase = 0, double kb = 1}) {
  double balance(double pH) {
    final h = math.pow(10, -pH).toDouble(), oh = kw / h;
    // Positive charges minus negative charges; falls steadily as pH rises.
    return h + strongNet + weakBase * kb / (kb + oh) - oh - weakAcid * ka / (ka + h);
  }

  var lo = -2.0, hi = 16.0;
  for (var i = 0; i < 80; i++) {
    final mid = (lo + hi) / 2;
    balance(mid) > 0 ? lo = mid : hi = mid;
  }
  return (lo + hi) / 2;
}

double phOf(Solute s, double c) => switch (s) {
      Solute.hcl => solvePh(strongNet: -c),
      Solute.naoh => solvePh(strongNet: c),
      Solute.acetic => solvePh(weakAcid: c, ka: s.k!),
      Solute.ammonia => solvePh(weakBase: c, kb: s.k!),
    };

/// Acid in the flask, NaOH in the burette. Volumes in mL, concentrations in mol/L.
class Titration {
  const Titration({required this.weak, required this.ca, required this.va, required this.cb});
  final bool weak;
  final double ca, va, cb;

  double get equivalence => ca * va / cb;

  double ph(double vb) {
    final total = va + vb;
    final acid = ca * va / total, base = cb * vb / total;
    return weak ? solvePh(strongNet: base, weakAcid: acid, ka: Solute.acetic.k!) : solvePh(strongNet: base - acid);
  }
}

// ───────────────────────────── Amounts ─────────────────────────────

/// a A + b B → c C, starting from masses in grams.
class LimitingRun {
  LimitingRun({required this.mA, required this.mB, required this.molarA, required this.molarB, required this.molarC, required this.a, required this.b, required this.c}) {
    nA = mA / molarA;
    nB = mB / molarB;
    extent = math.min(nA / a, nB / b);
  }
  final double mA, mB, molarA, molarB, molarC;
  final int a, b, c;
  late final double nA, nB, extent;

  /// Moles at a fraction [f] of the way through the reaction.
  double molA(double f) => nA - a * extent * f;
  double molB(double f) => nB - b * extent * f;
  double molC(double f) => c * extent * f;

  /// 0 = A runs out first, 1 = B, null = both together.
  int? get limiting {
    final ra = nA / a, rb = nB / b;
    if ((ra - rb).abs() <= 0.005 * math.max(ra, rb)) return null;
    return ra < rb ? 0 : 1;
  }

  double get productMass => molC(1) * molarC;
}

// ───────────────────────────── Rates and equilibrium ─────────────────────────────

/// k = A·e^(−Ea/RT), with Ea in kJ/mol.
double arrhenius(double a, double eaKj, double t) => a * math.exp(-eaKj * 1000 / (gasR * t));

/// Maxwell–Boltzmann spread of kinetic energy (per kJ/mol) at temperature [t].
double boltzmannEnergy(double eKj, double t) {
  final rt = gasR * t / 1000;
  return 2 * math.sqrt(eKj / math.pi) * math.pow(1 / rt, 1.5) * math.exp(-eKj / rt);
}

/// Share (0–1) of molecules with more than [eKj] kJ/mol at temperature [t]: the area under
/// [boltzmannEnergy] to the right of [eKj].
double fractionAbove(double eKj, double t) {
  const n = 400;
  final step = 40 * gasR * t / 1000 / n; // beyond 40 RT nothing is left
  var sum = 0.0;
  for (var i = 0; i < n; i++) {
    sum += boltzmannEnergy(eKj + (i + 0.5) * step, t);
  }
  return sum * step;
}

/// N₂O₄ ⇌ 2 NO₂. ΔH° = +57.2 kJ/mol, K_p(298 K) = 0.148.
class No2Equilibrium {
  static const dH = 57200.0;

  static double kc(double t) {
    final kp = 0.148 * math.exp(-dH / gasR * (1 / t - 1 / 298.15));
    return kp / (gasRBar * t);
  }

  /// Equilibrium moles of NO₂ when all nitrogen atoms add up to [nitrogen] moles in [v] litres.
  static double no2AtEquilibrium(double nitrogen, double v, double t) {
    final k = kc(t), total = nitrogen / v;
    final x = k / 4 * (math.sqrt(1 + 8 * total / k) - 1);
    return x * v;
  }

  static double q(double n2o4, double no2, double v) => n2o4 <= 0 ? double.infinity : (no2 / v) * (no2 / v) / (n2o4 / v);
}

// ───────────────────────────── Heat and gases ─────────────────────────────

/// Heating water from ice at −20 °C to steam at 120 °C at normal pressure.
class HeatingCurve {
  const HeatingCurve(this.grams);
  final double grams;
  static const cIce = 2.09, cWater = 4.18, cSteam = 2.01; // J/(g·K)
  static const fusion = 334.0, vapor = 2260.0; // J/g
  static const start = -20.0, end = 120.0;

  /// Heat needed for each stage, in joules: warm ice, melt, warm water, boil, warm steam.
  List<double> get stages =>
      [grams * cIce * 20, grams * fusion, grams * cWater * 100, grams * vapor, grams * cSteam * 20];

  double get total => stages.reduce((a, b) => a + b);

  /// Stage (0–4), how far through it (0–1), and the temperature after [q] joules.
  (int, double, double) at(double q) {
    const temps = [start, 0.0, 0.0, 100.0, 100.0, end];
    var left = q;
    final s = stages;
    for (var i = 0; i < 5; i++) {
      if (left <= s[i] || i == 4) {
        final f = (left / s[i]).clamp(0.0, 1.0);
        return (i, f, temps[i] + (temps[i + 1] - temps[i]) * f);
      }
      left -= s[i];
    }
    return (4, 1, end);
  }
}

/// Ideal-gas pressure in bar (litres, kelvin).
double idealPressure(double n, double t, double v) => n * gasRBar * t / v;

/// Van der Waals pressure in bar for nitrogen.
double nitrogenPressure(double n, double t, double v) {
  const a = 1.370, b = 0.0387;
  return n * gasRBar * t / (v - n * b) - a * n * n / (v * v);
}

// ───────────────────────────── Electrochemistry ─────────────────────────────

enum Metal {
  mg('Mg', 'Magnesium', 2, -2.37),
  al('Al', 'Aluminium', 3, -1.66),
  zn('Zn', 'Zinc', 2, -0.76),
  fe('Fe', 'Iron', 2, -0.44),
  ni('Ni', 'Nickel', 2, -0.26),
  cu('Cu', 'Copper', 2, 0.34),
  ag('Ag', 'Silver', 1, 0.80);

  const Metal(this.symbol, this.fullName, this.charge, this.e0);
  final String symbol, fullName;
  final int charge;

  /// Standard reduction potential, volts.
  final double e0;

  String get ion => '$symbol${const {1: '⁺', 2: '²⁺', 3: '³⁺'}[charge]}';
}

/// Two metals in their own salt solutions. The electrode with the lower potential gives up electrons.
class GalvanicCell {
  GalvanicCell(this.left, this.cLeft, this.right, this.cRight, {this.t = 298.15});
  final Metal left, right;
  final double cLeft, cRight, t;

  /// Nernst potential of one half-cell.
  double _half(Metal m, double c) => m.e0 + gasR * t / (m.charge * faraday) * math.log(c);
  double get eLeft => _half(left, cLeft);
  double get eRight => _half(right, cRight);

  bool get leftIsAnode => eLeft <= eRight;
  Metal get anode => leftIsAnode ? left : right;
  Metal get cathode => leftIsAnode ? right : left;
  double get voltage => (eRight - eLeft).abs();

  /// With both solutions at 1 mol/L. Negative if the concentrations turned the cell round.
  double get standard => cathode.e0 - anode.e0;

  /// Electrons in the balanced equation.
  int get electrons => anode.charge * cathode.charge ~/ anode.charge.gcd(cathode.charge);

  /// ΔG in kJ per mole of reaction.
  double get deltaG => -electrons * faraday * voltage / 1000;
}

// ───────────────────────────── Hydrogen orbitals ─────────────────────────────

enum Orbital {
  s1('1s', 1, 0),
  s2('2s', 2, 0),
  p2('2p', 2, 1),
  s3('3s', 3, 0),
  p3('3p', 3, 1),
  dz3('3d z²', 3, 2),
  dxz3('3d xz', 3, 2);

  const Orbital(this.label, this.n, this.l);
  final String label;
  final int n, l;

  int get radialNodes => n - l - 1;

  /// How far out the picture reaches for hydrogen, in Bohr radii.
  double get extent => const {1: 5.0, 2: 13.0, 3: 25.0}[n]!;

  /// Radial part (not normalised) at [r] Bohr radii from a nucleus of charge [z].
  double radial(double r, double z) {
    final p = z * r;
    return switch ((n, l)) {
      (1, _) => math.exp(-p),
      (2, 0) => (2 - p) * math.exp(-p / 2),
      (2, _) => p * math.exp(-p / 2),
      (3, 0) => (27 - 18 * p + 2 * p * p) * math.exp(-p / 3),
      (3, 1) => (6 - p) * p * math.exp(-p / 3),
      _ => p * p * math.exp(-p / 3),
    };
  }

  /// Angular part for a unit direction, scaled so its largest size is 1.
  double angular(double x, double y, double z) => switch (this) {
        Orbital.p2 || Orbital.p3 => z,
        Orbital.dz3 => (3 * z * z - 1) / 2,
        Orbital.dxz3 => 2 * x * z,
        _ => 1,
      };

  /// Energy in electronvolts for a one-electron atom.
  double energy(double z) => -13.606 * z * z / (n * n);
}
