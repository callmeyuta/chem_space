import 'dart:math' as math;

import 'package:chem_space/chem/chemistry.dart';
import 'package:chem_space/chem/elements.dart';
import 'package:chem_space/chem/equation.dart';
import 'package:chem_space/chem/periodic.dart';
import 'package:chem_space/practice/bank.dart';
import 'package:chem_space/practice/question.dart';
import 'package:chem_space/visualizers/atom_labs.dart';
import 'package:chem_space/visualizers/balance_lab.dart';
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

  test('periodic table: 118 elements in the right places', () {
    expect(periodicTable.length, 118);
    expect({for (final e in periodicTable) e.symbol}.length, 118);
    expect({for (final e in periodicTable) e.name}.length, 118);
    expect({for (final e in periodicTable) e.cell}.length, 118, reason: 'two elements share a box');
    for (final (i, e) in elements.indexed) {
      expect((periodicTable[i].symbol, periodicTable[i].name), (e.symbol, e.name));
    }
    const known = {
      'Fe': (26, 8, 4), 'Br': (35, 17, 4), 'Ag': (47, 11, 5), 'Sn': (50, 14, 5), 'I': (53, 17, 5), 'Hf': (72, 4, 6), //
      'W': (74, 6, 6), 'Au': (79, 11, 6), 'Pb': (82, 14, 6), 'Rn': (86, 18, 6), 'Rf': (104, 4, 7), 'Og': (118, 18, 7),
    };
    known.forEach((s, v) => expect((elementBySymbol[s]!.z, elementBySymbol[s]!.group, elementBySymbol[s]!.period), v, reason: s));
    expect((elementBySymbol['U']!.z, elementBySymbol['La']!.cell, elementBySymbol['Lu']!.cell, elementBySymbol['Lr']!.cell), (92, (3, 8), (17, 8), (17, 9)));
    final counts = {for (final t in ElementType.values) t: periodicTable.where((e) => e.type == t).length};
    expect(counts.values.toList(), [6, 6, 35, 8, 6, 7, 5, 6, 15, 15, 9]);
    expect(periodicTable.where((e) => e.state == 'Liquid').map((e) => e.symbol), ['Br', 'Hg']);
    expect(periodicTable.where((e) => e.state == 'Gas').length, 11);
    // Outer electrons agree with the shell model of the atom lesson.
    for (final e in periodicTable.take(20)) {
      expect(e.outer, electronShells(e.z).last, reason: e.symbol);
    }
  });

  test('memory tricks: every word fits its symbol, and the order is right', () {
    for (final t in memoryTricks) {
      for (final (s, w) in t.words) {
        expect(elementBySymbol, contains(s));
        expect(w[0].toUpperCase(), s[0], reason: '$s: $w');
        if (s.length > 1 && t.sentence) expect(w.toLowerCase().substring(1), contains(s[1]), reason: '$s: $w');
      }
    }
    List<int> z(String title) => [for (final w in memoryTricks.firstWhere((t) => t.title == title).words) elementBySymbol[w.$1]!.z];
    List<int> range(int a, int b) => [for (var i = a; i <= b; i++) i];
    expect(z('Elements 1–10'), range(1, 10));
    expect(z('Elements 11–20'), range(11, 20));
    expect(z('Row 4 transition metals'), range(21, 30));
    List<int> all(ElementType t) => [for (final e in periodicTable) if (e.type == t) e.z];
    expect(z('Alkali metals'), all(ElementType.alkali));
    expect(z('Alkaline earth metals'), all(ElementType.alkalineEarth));
    expect(z('Halogens'), [...all(ElementType.halogen), 117]);
    expect(z('Noble gases'), all(ElementType.noble));
    expect(z('Metalloids'), all(ElementType.metalloid));
  });

  test('equations: textbook answers', () {
    const answers = {
      'Water': [2, 1, 2], 'Ammonia': [1, 3, 2], 'Table salt': [2, 1, 2], 'Hydrogen peroxide': [2, 2, 1], 'Burning methane': [1, 2, 1, 2], //
      'Rusting': [4, 3, 2], 'Zinc in acid': [1, 2, 1, 1], 'Thermite': [1, 2, 1, 2], 'Iron from ore': [1, 3, 2, 3], 'Neutralising acid': [2, 1, 1, 2],
      'Oxygen from a solid': [2, 2, 3], 'Burning propane': [1, 5, 3, 4], 'Photosynthesis': [6, 6, 1, 6], 'Burning octane': [2, 25, 16, 18],
      'Burning ammonia': [4, 5, 4, 6], 'Aluminium in acid': [2, 3, 1, 3], 'Copper in nitric acid': [3, 8, 3, 2, 4], 'Burning magnesium': [2, 1, 2],
    };
    expect(reactionPresets.map((p) => p.title).toSet(), answers.keys.toSet());
    for (final p in reactionPresets) {
      expect(p.equation.answer, answers[p.title], reason: p.title);
      expect(p.equation.balanced(p.equation.answer), isTrue, reason: p.title);
      expect(p.equation.balanced(List.filled(p.equation.all.length, 1)), isFalse, reason: '${p.title} is already balanced');
    }
    // Typed in different ways, and a famously hard one.
    expect(Equation.parse('2 H₂ + O₂ → H₂O').answer, [2, 1, 2]);
    expect(Equation.parse('Ca(OH)2+HCl=CaCl2+H2O').answer, [1, 2, 1, 2]);
    expect(Equation.parse('KMnO4 + HCl -> KCl + MnCl2 + H2O + Cl2').answer, [2, 16, 2, 2, 8, 5]);
    expect(parseFormula('Al2(SO4)3'), {'Al': 2, 'S': 3, 'O': 12});
  });

  test('hints always lead to the answer, from any starting point', () {
    final r = math.Random(1);
    for (final p in reactionPresets) {
      for (var run = 0; run < 40; run++) {
        var k = [for (final _ in p.equation.all) run == 0 ? 1 : 1 + r.nextInt(12)];
        for (var step = 0; step <= k.length; step++) {
          final h = p.equation.hint(k);
          if (h == null) break;
          expect(k[h.species], isNot(h.number), reason: '${p.title}: a hint that changes nothing');
          k = [...k]..[h.species] = h.number;
        }
        expect(k, p.equation.answer, reason: p.title);
      }
    }
  });

  test('bad equations get a clear message, never a crash', () {
    const bad = {
      '': 'arrow', 'H2 + O2': 'arrow', 'H2 + -> H2O': 'missing', 'H2 -> ': 'missing', 'h2 + O2 -> H2O': 'capital', 'Xx + O2 -> XxO2': 'no element', //
      'H2 + O2 -> CO2': 'only on the', 'Ca(OH2 -> CaO + H2O': 'never closed', 'CaOH)2 -> CaO': 'too many', 'H2O -> H2O': 'twice', 'H0 -> H2': '1 to 99',
      'CO2 + C2O4 -> C3O5': 'whole numbers', 'H2O2 + H2 + O2 -> H2O': 'many different', 'C100H2 -> C + H2': '1 to 99', '() -> H2': 'empty',
      'H2 -> H2* ': 'can\'t be used', 'H999999999999999999999999 -> H2': '1 to 99',
    };
    bad.forEach((text, part) => expect(() => Equation.parse(text), throwsA(isA<EquationError>().having((e) => e.message, 'message', contains(part))), reason: text));
  });

  test('drawn molecules contain the atoms in their formula', () {
    for (final p in reactionPresets) {
      for (final (i, f) in p.equation.all.indexed) {
        expect(sketchFor(f, p.equation.atoms[i]).count, p.equation.atoms[i], reason: f);
      }
    }
    expect(sketchFor('x', {'C': 20, 'H': 30, 'O': 10}).atoms.length, 60);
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

  // Each of these once said one thing in one place and something else in another.
  group('the app agrees with itself:', () {
    test('every angle in a drawn molecule is one the lesson states', () {
      for (final e in VseprShape.all.entries) {
        final bonds = vseprDirections(e.key.$1, e.key.$2).$1;
        final stated = [for (final m in RegExp(r'[\d.]+').allMatches(e.value.angles)) double.parse(m[0]!)];
        for (var i = 0; i < bonds.length; i++) {
          for (var j = i + 1; j < bonds.length; j++) {
            final a = angleBetween(bonds[i], bonds[j]);
            if (a > 165) continue; // across the molecule
            expect(stated.any((s) => (s - a).abs() < 1), isTrue, reason: '${e.value.example}: drawn $a, stated ${e.value.angles}');
          }
        }
        for (final s in stated) {
          expect([for (var i = 0; i < bonds.length; i++) for (var j = 0; j < i; j++) angleBetween(bonds[i], bonds[j])].any((a) => (s - a).abs() < 1), isTrue,
              reason: '${e.value.example}: $s° is stated but not drawn');
        }
      }
    });

    test('titration lab and quiz recommend the same indicator', () {
      const ethanoic = Titration(weak: true, ca: 0.1, va: 25, cb: 0.1);
      expect(Indicator.phenolphthalein.fit(ethanoic), IndicatorFit.good);
      expect(Indicator.bromothymol.fit(ethanoic), IndicatorFit.usable);
      expect(Indicator.methylOrange.fit(ethanoic), IndicatorFit.wrong);
      final q = practiceBank.firstWhere((t) => t.id == 'titration.indicator').make(math.Random(1)).answer as ChoiceAnswer;
      for (final (i, choice) in q.choices.indexed) {
        final named = Indicator.values.where((x) => choice.text.startsWith(x.label));
        if (named.isNotEmpty) expect(i == q.correct, named.single.fit(ethanoic) == IndicatorFit.good, reason: choice.text);
      }
      // Phenolphthalein is never called wrong in this lab, whatever the sliders say.
      for (final weak in [true, false]) {
        for (final ca in [0.02, 0.05, 0.2]) {
          for (final cb in [0.05, 0.1, 0.2]) {
            expect(Indicator.phenolphthalein.fit(Titration(weak: weak, ca: ca, va: 25, cb: cb)), isNot(IndicatorFit.wrong));
          }
        }
      }
    });

    test('share of molecules above the barrier matches the exact formula', () {
      // erfc(√x) + 2√(x/π)·e^(−x), with x = Eₐ/RT, worked out separately.
      expect(fractionAbove(15, 300), closeTo(0.0073, 1e-4));
      expect(fractionAbove(15, 350), closeTo(0.0161, 1e-4));
      expect(fractionAbove(15, 400), closeTo(0.0290, 1e-4));
      expect(fractionAbove(1e-6, 350), closeTo(1, 5e-3)); // nearly every molecule has more than no energy
    });

    test('family question: the right answer shares the column and the outer electrons, the wrong ones do not', () {
      final t = practiceBank.firstWhere((t) => t.id == 'periodic.family');
      TableElement named(String n) => periodicTable.firstWhere((e) => e.name.toLowerCase() == n.toLowerCase());
      for (var seed = 0; seed < 400; seed++) {
        final q = t.make(math.Random(seed));
        final asked = named(q.prompt.split('like ').last.replaceAll('?', ''));
        final a = q.answer as ChoiceAnswer;
        for (final (i, choice) in a.choices.indexed) {
          final e = named(choice.text);
          expect(e.group == asked.group, i == a.correct, reason: '${q.prompt} ${choice.text}');
          if (i == a.correct) expect(e.outer, asked.outer, reason: '${q.prompt} ${choice.text}');
        }
      }
    });
  });
}
