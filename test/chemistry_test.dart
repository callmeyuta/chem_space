import 'dart:math' as math;

import 'package:chem_space/chem/chemistry.dart';
import 'package:chem_space/chem/elements.dart';
import 'package:chem_space/visualizers/atom_labs.dart';
import 'package:chem_space/visualizers/reaction_labs.dart';
import 'package:chem_space/visualizers/solution_labs.dart';
import 'package:chem_space/visualizers/view3d.dart';
import 'package:flutter_test/flutter_test.dart';

double angleBetween(Vec3 a, Vec3 b) => math.acos((a.x * b.x + a.y * b.y + a.z * b.z).clamp(-1.0, 1.0)) * 180 / math.pi;

void main() {
  test('elements: 20 of them, each stable isotope heavier than its protons', () {
    expect(elements.length, 20);
    expect(elements[5].name, 'Carbon');
    expect(elements[19].symbol, 'Ca');
    expect(elements[5].stable, isNot(contains(14)));
    for (final (i, e) in elements.indexed) {
      expect(e.stable.every((a) => a >= i + 1), isTrue, reason: e.name);
    }
    expect(electronShells(11), [2, 8, 1]);
    expect(electronShells(20), [2, 8, 8, 2]);
    expect(electronShells(0), isEmpty);
    expect([chargeText(1), chargeText(-2), chargeText(0)], ['+', '2−', '']);
  });

  test('pH: strong, weak and very dilute solutions', () {
    expect(phOf(Solute.hcl, 0.01), closeTo(2, 1e-3));
    expect(phOf(Solute.naoh, 0.01), closeTo(12, 1e-3));
    expect(phOf(Solute.acetic, 0.1), closeTo(2.88, 0.01));
    expect(phOf(Solute.ammonia, 0.1), closeTo(11.13, 0.01));
    expect(phOf(Solute.hcl, 1e-8), closeTo(6.98, 0.01)); // not 8!
  });

  test('titration: start, half way, equivalence and excess', () {
    const weak = Titration(weak: true, ca: 0.1, va: 25, cb: 0.1), strong = Titration(weak: false, ca: 0.1, va: 25, cb: 0.1);
    expect(weak.equivalence, closeTo(25, 1e-9));
    expect(weak.ph(12.5), closeTo(4.74, 0.01));
    expect(weak.ph(25), closeTo(8.72, 0.01));
    expect(strong.ph(0), closeTo(1, 1e-3));
    expect(strong.ph(25), closeTo(7, 0.01));
    expect(strong.ph(50), closeTo(12.52, 0.01));
  });

  test('indicators sit where the lesson says', () {
    expect(Indicator.phenolphthalein.at(4), Indicator.phenolphthalein.acid);
    expect(Indicator.phenolphthalein.at(12), Indicator.phenolphthalein.base);
  });

  test('galvanic cells', () {
    final daniell = GalvanicCell(Metal.zn, 1, Metal.cu, 1);
    expect(daniell.voltage, closeTo(1.10, 1e-9));
    expect(daniell.anode, Metal.zn);
    expect(daniell.deltaG, closeTo(-212.3, 0.1));
    expect(GalvanicCell(Metal.zn, 1, Metal.cu, 1e-4).voltage, closeTo(0.982, 1e-3));
    // Swapping sides changes nothing but the direction.
    final swapped = GalvanicCell(Metal.cu, 1, Metal.zn, 1);
    expect(swapped.voltage, closeTo(1.10, 1e-9));
    expect(swapped.leftIsAnode, isFalse);
    // Different ion charges: compare with E = E° − RT/nF · ln Q done the long way.
    final alAg = GalvanicCell(Metal.al, 0.01, Metal.ag, 0.1);
    expect(alAg.electrons, 3);
    final q = 0.01 / math.pow(0.1, 3);
    expect(alAg.voltage, closeTo(2.46 - gasR * 298.15 / (3 * faraday) * math.log(q), 1e-9));
    // Concentration cell: the dilute side is the anode.
    final conc = GalvanicCell(Metal.cu, 0.001, Metal.cu, 1);
    expect(conc.leftIsAnode, isTrue);
    expect(conc.voltage, closeTo(0.0888, 1e-3));
  });

  test('every reaction: the stored answer balances, and is the simplest one', () {
    for (final r in Reaction.values) {
      expect(r.balanced(r.answer), isTrue, reason: r.title);
      expect(r.balanced(List.filled(r.all.length, 1)), isFalse, reason: r.title);
      expect(r.answer.reduce((a, b) => a.gcd(b)), 1, reason: r.title);
    }
  });

  test('drawn molecules contain the atoms in their formula', () {
    const sub = {'₂': '2', '₃': '3', '₄': '4', '₈': '8'};
    for (final s in Reaction.values.expand((r) => r.all)) {
      final plain = s.formula.split('').map((x) => sub[x] ?? x).join();
      final want = <String, int>{};
      for (final m in RegExp(r'([A-Z][a-z]?)(\d*)').allMatches(plain)) {
        want[m[1]!] = m[2]!.isEmpty ? 1 : int.parse(m[2]!);
      }
      expect(s.molecule.count, want, reason: s.formula);
    }
  });

  test('limiting reactant: 4 g of hydrogen with 48 g of oxygen', () {
    final run = LimitingRun(mA: 4, mB: 48, molarA: 2.016, molarB: 31.998, molarC: 18.015, a: 2, b: 1, c: 2);
    expect(run.limiting, 0);
    expect(run.productMass, closeTo(35.74, 0.02));
    // Mass is conserved.
    expect(run.productMass + run.molB(1) * 31.998, closeTo(52, 0.02));
  });

  test('rates: the values used in the lesson and its code', () {
    expect(arrhenius(5, 15, 300), closeTo(0.0122, 1e-4));
    expect(arrhenius(5, 15, 400), closeTo(0.0550, 1e-4));
    // The energy distribution adds up to 1.
    var sum = 0.0;
    for (var e = 0.0; e < 80; e += 0.01) {
      sum += boltzmannEnergy(e + 0.005, 400) * 0.01;
    }
    expect(sum, closeTo(1, 1e-3));
  });

  test('equilibrium: Q equals K at the calculated amounts; heat raises K; squeezing makes more N2O4', () {
    for (final (t, v) in [(298.0, 5.0), (350.0, 1.0), (260.0, 10.0)]) {
      final n2 = No2Equilibrium.no2AtEquilibrium(2, v, t);
      expect(No2Equilibrium.q((2 - n2) / 2, n2, v), closeTo(No2Equilibrium.kc(t), No2Equilibrium.kc(t) * 1e-6));
    }
    expect(No2Equilibrium.kc(298.15), closeTo(5.97e-3, 1e-5));
    expect(No2Equilibrium.kc(350), greaterThan(No2Equilibrium.kc(300)));
    expect(No2Equilibrium.no2AtEquilibrium(2, 2.5, 298), lessThan(No2Equilibrium.no2AtEquilibrium(2, 5, 298)));
    expect(No2Equilibrium.no2AtEquilibrium(2, 2.5, 298) / 2.5, greaterThan(No2Equilibrium.no2AtEquilibrium(2, 5, 298) / 5));
  });

  test('heating curve: 100 g from -20 to 120 °C', () {
    const h = HeatingCurve(100);
    expect(h.total, closeTo(309400, 200));
    expect(h.at(0), (0, 0.0, -20.0));
    expect(h.at(20000).$3, 0); // melting
    expect(h.at(150000).$3, 100); // boiling
    expect(h.at(h.total).$3, closeTo(120, 1e-9));
  });

  test('gases', () {
    expect(idealPressure(1, 273.15, 22.71), closeTo(1, 1e-3));
    expect(nitrogenPressure(1, 300, 24), closeTo(idealPressure(1, 300, 24), 0.01));
    expect(nitrogenPressure(3, 600, 1), greaterThan(idealPressure(3, 600, 1)));
  });

  test('VSEPR: directions are unit length, with the measured angles', () {
    for (final e in VseprShape.all.entries) {
      final (b, l) = vseprDirections(e.key.$1, e.key.$2);
      expect((b.length, l.length), e.key);
      for (final v in [...b, ...l]) {
        expect(v.x * v.x + v.y * v.y + v.z * v.z, closeTo(1, 1e-9));
      }
    }
    double first(int b, int l) => angleBetween(vseprDirections(b, l).$1[0], vseprDirections(b, l).$1[1]);
    expect(first(2, 0), closeTo(180, 1e-6));
    expect(first(4, 0), closeTo(109.47, 0.01));
    expect(first(3, 1), closeTo(107, 1e-6));
    expect(first(2, 2), closeTo(104.5, 1e-6));
    // XeF2 is straight and XeF4 is flat.
    expect(first(2, 3), closeTo(180, 1e-6));
    expect(vseprDirections(4, 2).$1.every((v) => v.z.abs() < 1e-9), isTrue);
  });

  test('orbitals: energies, peaks and symmetric lobes', () {
    expect(Orbital.s1.energy(1), closeTo(-13.6, 0.01));
    expect(Orbital.s2.energy(1), Orbital.p2.energy(1));
    double peak(Orbital o, double z) {
      var best = 0.0, at = 0.0;
      for (var r = 0.01; r < 30; r += 0.01) {
        final f = math.pow(r * o.radial(r, z), 2).toDouble();
        if (f > best) (best, at) = (f, r);
      }
      return at;
    }

    expect(peak(Orbital.s1, 1), closeTo(1, 0.011));
    expect(peak(Orbital.p2, 1), closeTo(4, 0.011));
    expect(peak(Orbital.s1, 2), closeTo(0.5, 0.011));
    expect([for (final o in Orbital.values) o.radialNodes], [0, 1, 0, 2, 1, 0, 0]);
    final (plus, minus) = orbitalCloud(Orbital.p2, 1);
    expect(plus.every((v) => v.z >= 0), isTrue);
    expect(minus.every((v) => v.z <= 0), isTrue);
    expect(plus.length / minus.length, closeTo(1, 0.15));
    expect(orbitalCloud(Orbital.s1, 1).$2, isEmpty);
  });
}
