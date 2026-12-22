import 'dart:math' as math;

import '../../chem/chemistry.dart';
import '../builders.dart';
import '../question.dart';

final matterQuestions = <PracticeTemplate>[
  // ───────────────────────────── Heating ─────────────────────────────
  PracticeTemplate('heating.warm', 'heating', PracticeKind.calculation, (r) {
    final m = r.between(50, 500, 50), t1 = r.between(10, 30, 5), t2 = r.between(50, 95, 5);
    final q = m * 4.18 * (t2 - t1) / 1000;
    return numberQuestion(
      prompt: px('How much heat, in kJ, warms {0} g of water from {1} °C to {2} °C? (c = 4.18 J/(g·K))', [num2(m), num2(t1), num2(t2)]),
      answer: q,
      unit: 'kJ',
      formula: Formula(r'Q = \dfrac{m\,c\,(T_2 - T_1)}{1000}', const Quantity('Q', 'kJ'),
          const [Quantity('m', 'g'), Quantity('c', 'J/(g·K)', 4.18), Quantity('T_2', '°C'), Quantity('T_1', '°C')], (x) => x[0] * x[1] * (x[2] - x[3]) / 1000,
          example: [m, 4.18, t2, t1]),
      mistakes: [
        Mistake(m * 4.18 * t2 / 1000, px('You used the final temperature. What counts is the **rise**: final minus starting temperature.')),
        Mistake(m * (t2 - t1) / 1000, px('You left out c. Each gram of water needs 4.18 J per degree.')),
      ],
      solution: tex(r'Q = #0 \times 4.18 \times (#1 - #2) = #3\ \text{J} = #4\ \text{kJ}', [m, t2, t1, q * 1000, q]),
    );
  }),
  PracticeTemplate('heating.boil', 'heating', PracticeKind.calculation, (r) {
    final m = r.between(20, 200, 20), p = r.pick([500.0, 1000.0, 1500.0, 2000.0]);
    final t = m * 2260 / p;
    return numberQuestion(
      prompt: px('A {0} W heater boils away {1} g of water that is already at 100 °C. How many seconds does it take? (L = 2260 J/g)', [num2(p, 4), num2(m)]),
      answer: t,
      unit: 's',
      formula: Formula(r't = \dfrac{m\,L}{P}', const Quantity('t', 's'), const [Quantity('m', 'g'), Quantity('L', 'J/g', 2260), Quantity('P', 'W')], (x) => x[0] * x[1] / x[2],
          example: [m, 2260, p]),
      mistakes: [
        Mistake(m * 334 / p, px('You used 334 J/g, the heat for **melting** ice. Boiling needs 2260 J/g.')),
        Mistake(m * 4.18 * 100 / p, px('That warms the water by 100 degrees. It is already at 100 °C, so use the latent heat L.')),
      ],
      solution: steps([tex(r'Q = m L = #0 \times 2260 = #1\ \text{J}', [m, m * 2260]), tex(r't = \dfrac{Q}{P} = #0\ \text{s}', [t])]),
    );
  }),
  PracticeTemplate('heating.power', 'heating', PracticeKind.graph, (r) {
    double curve(double t, double speed, double boil) {
      final x = t * speed;
      return x < 4 ? boil * x / 4 : boil;
    }

    return graphChangeQuestion(
      r,
      prompt: px('Water is heated until it boils. How does the graph look with a **stronger heater**? (Dashed: before.)'),
      xLabel: px('time'),
      yLabel: px('temperature'),
      before: Curve.fn((t) => curve(t, 0.6, 10), 10),
      options: [
        (Curve.fn((t) => curve(t, 1.3, 10), 10), px('It warms faster, and levels off at the same boiling point.')),
        (Curve.fn((t) => curve(t, 1.0, 14), 10), px('A stronger heater cannot push boiling water above 100 °C. The extra heat only makes steam faster.')),
        (Curve.fn((t) => curve(t, 0.4, 10), 10), px('This warms more slowly: a weaker heater, or more water.')),
        (Curve.fn((t) => 1.5 * t, 10), px('The temperature has to stop rising while the water boils.')),
      ],
      solution: px('Power sets how fast heat goes in. The boiling point depends on the liquid and the air pressure, not on the heater.'),
    );
  }),
  PracticeTemplate(
      'heating.flat',
      'heating',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px('Ice at 0 °C is being heated and is melting, but the thermometer does not move. Where does the heat go?'),
            correct: Choice(px('Into breaking the ice structure apart'), why: px('The energy loosens molecules from their fixed places instead of speeding them up.')),
            wrong: [
              Choice(px('Into making the molecules move faster'), why: px('Faster molecules would show up as a higher temperature.')),
              Choice(px('It is lost to the room'), why: px('Even with perfect insulation the temperature would stay at 0 °C until all the ice had melted.')),
              Choice(px('Nowhere: melting needs no energy'), why: px('Melting 1 g of ice takes 334 J.')),
            ],
            solution: px('This is latent ("hidden") heat: energy that changes the state, not the temperature.'),
          )),

  // ───────────────────────────── Gas ─────────────────────────────
  PracticeTemplate('gas.pressure', 'gas', PracticeKind.calculation, (r) {
    final n = r.between(0.5, 3, 0.5), c = r.between(20, 120, 10), v = r.between(5, 30, 5);
    final p = idealPressure(n, c + 273.15, v);
    return numberQuestion(
      prompt: px('What is the pressure, in bar, of {0} mol of gas in a {1} L bottle at {2} °C? (R = 0.08314 L·bar/(mol·K))', [num2(n), num2(v), num2(c)]),
      answer: p,
      unit: 'bar',
      formula: Formula(r'P = \dfrac{n R T}{V}', const Quantity('P', 'bar'),
          const [Quantity('n', 'mol'), Quantity('R', 'L·bar/(mol·K)', 0.08314), Quantity('T', 'K'), Quantity('V', 'L')], (x) => x[0] * x[1] * x[2] / x[3],
          example: [n, gasRBar, c + 273.15, v]),
      mistakes: [
        Mistake(n * gasRBar * c / v, px('You used °C. The gas law needs **kelvin**: add 273.15.')),
        Mistake(n * gasRBar * (c + 273.15) * v, px('You multiplied by the volume. More space means **less** pressure: divide by V.')),
      ],
      solution: steps([tex(r'T = #0 + 273 = #1\ \text{K}', [c, c + 273]), tex(r'P = \dfrac{#0 \times 0.08314 \times #1}{#2} = #3\ \text{bar}', [n, c + 273, v, p])]),
    );
  }),
  PracticeTemplate('gas.boyle', 'gas', PracticeKind.calculation, (r) {
    final p1 = r.between(1, 3, 0.5), v1 = r.between(6, 24, 2), k = r.pick([2.0, 3.0, 4.0, 5.0]);
    final v2 = v1 / k;
    return numberQuestion(
      prompt: px('A gas at {0} bar fills {1} L. It is squeezed to {2} L at the same temperature. What is the new pressure?', [num2(p1), num2(v1), num2(v2)]),
      answer: p1 * v1 / v2,
      unit: 'bar',
      formula: Formula(r'P_2 = \dfrac{P_1 V_1}{V_2}', const Quantity('P_2', 'bar'), const [Quantity('P_1', 'bar'), Quantity('V_1', 'L'), Quantity('V_2', 'L')],
          (x) => x[0] * x[1] / x[2],
          example: [p1, v1, v2]),
      mistakes: [Mistake(p1 * v2 / v1, px('The pressure went down in your answer. Squeezing a gas must make it go **up**.'))],
      solution: steps([
        px(r'At constant temperature $P V$ stays the same.'),
        tex(r'P_2 = \dfrac{#0 \times #1}{#2} = #3\ \text{bar}', [p1, v1, v2, p1 * v1 / v2]),
      ]),
    );
  }),
  PracticeTemplate('gas.isotherm', 'gas', PracticeKind.graph, (r) {
    return graphChangeQuestion(
      r,
      prompt: px('The graph shows pressure against volume for a gas. How does it look at **twice the temperature** in kelvin? (Dashed: before.)'),
      xLabel: 'V',
      yLabel: 'P',
      before: Curve.fn((v) => 8 / v, 10, xMin: 1),
      options: [
        (Curve.fn((v) => 16 / v, 10, xMin: 1), px('The same kind of curve, with twice the pressure at every volume.')),
        (Curve.fn((v) => 4 / v, 10, xMin: 1), px('This is half the pressure: a colder gas.')),
        (Curve.fn((v) => 8 / v + 5, 10, xMin: 1), px('The curve is multiplied, not lifted by a fixed amount. At very large volume the pressure must still go towards zero.')),
        (Curve.fn((v) => 16 - 1.6 * v, 10, xMin: 1), px('Pressure against volume is a curve (P = nRT/V), not a straight line.')),
      ],
      solution: px(r'$P = nRT/V$: doubling T doubles P at every V.'),
    );
  }),
  PracticeTemplate(
      'gas.kelvin',
      'gas',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px('A sealed can is heated from 20 °C to 40 °C. What happens to the pressure inside?'),
            correct: Choice(px('It rises by about 7 %'), why: px('In kelvin it goes from 293 to 313, and 313 / 293 = 1.07.')),
            wrong: [
              Choice(px('It doubles'), why: px('Only if the **kelvin** temperature doubled. 0 °C is not "no temperature".')),
              Choice(px('It stays the same, because the can is sealed'), why: px('No gas escapes, but the molecules hit the walls harder and more often.')),
              Choice(px('It falls by about 7 %'), why: px('Hotter gas in the same space pushes more, not less.')),
            ],
            solution: tex(r'\dfrac{P_2}{P_1} = \dfrac{T_2}{T_1} = \dfrac{313}{293} = 1.07'),
          )),
];

final solutionQuestions = <PracticeTemplate>[
  // ───────────────────────────── pH ─────────────────────────────
  PracticeTemplate('ph.strong', 'ph', PracticeKind.calculation, (r) {
    final c = r.pick([0.5, 0.2, 0.05, 0.02, 0.005, 0.003, 0.0004]);
    final ph = -log10(c);
    return numberQuestion(
      prompt: px('What is the pH of {0} mol/L hydrochloric acid (a strong acid)?', [num2(c)]),
      answer: ph,
      unit: '',
      formula: Formula(r'\text{pH} = -\log_{10} c', const Quantity(r'\text{pH}'), const [Quantity('c', 'mol/L')], (x) => -log10(x[0]), example: [c]),
      mistakes: [
        Mistake(14 - ph, px('That is the pOH. For an acid, take −log of the concentration directly.')),
        Mistake(-math.log(c), px('You used the natural log (ln). pH uses log to base 10.')),
        Mistake(log10(c), px('pH has a minus sign: −log₁₀ of the concentration.')),
      ],
      solution: steps([px('A strong acid splits completely, so the hydrogen-ion concentration equals the acid concentration.'), tex(r'\text{pH} = -\log_{10}(#0) = #1', [c, ph])]),
    );
  }),
  PracticeTemplate('ph.base', 'ph', PracticeKind.calculation, (r) {
    final c = r.pick([0.5, 0.2, 0.05, 0.02, 0.005, 0.002]);
    final ph = 14 + log10(c);
    return numberQuestion(
      prompt: px('What is the pH of {0} mol/L sodium hydroxide (a strong base) at 25 °C?', [num2(c)]),
      answer: ph,
      unit: '',
      relTolerance: 0.01,
      formula: Formula(r'\text{pH} = 14 + \log_{10} c', const Quantity(r'\text{pH}'), const [Quantity('c', 'mol/L')], (x) => 14 + log10(x[0]), example: [c]),
      mistakes: [Mistake(-log10(c), px('That is the pOH. A base must have a pH above 7: subtract your number from 14.'))],
      solution: steps([tex(r'\text{pOH} = -\log_{10}(#0) = #1', [c, 14 - ph]), tex(r'\text{pH} = 14 - \text{pOH} = #0', [ph])]),
    );
  }),
  PracticeTemplate('ph.step', 'ph', PracticeKind.theory, (r) {
    final a = 2 + r.nextInt(3), d = 2 + r.nextInt(2);
    final f = math.pow(10, d).toInt();
    return choiceQuestion(
      r,
      prompt: px('Solution A has pH {0} and solution B has pH {1}. How do their hydrogen-ion concentrations compare?', [a, a + d]),
      correct: Choice(px('A has {0} times more', [f]), why: px('Each pH step is a factor of 10, and lower pH means more hydrogen ions.')),
      wrong: [
        Choice(px('A has {0} times more', [d]), why: px('The scale is not linear: each step **multiplies** by 10.')),
        Choice(px('B has {0} times more', [f]), why: px('Right factor, wrong way round. A **lower** pH means more hydrogen ions.')),
        Choice(px('A has {0} times more', [10 * d]), why: px('Multiply the tens, don\'t add them: {0} steps give 10 to the power {0}.', [d])),
      ],
      solution: tex(r'\dfrac{10^{-#0}}{10^{-#1}} = 10^{#2} = #3', [a, a + d, d, f]),
    );
  }),

  // ───────────────────────────── Titration ─────────────────────────────
  PracticeTemplate('titration.concentration', 'titration', PracticeKind.calculation, (r) {
    final va = r.pick([10.0, 20.0, 25.0]), cb = r.pick([0.05, 0.1, 0.2]), vb = r.between(12, 38, 0.5);
    final ca = cb * vb / va;
    return numberQuestion(
      prompt: px('{0} mL of hydrochloric acid needs {1} mL of {2} mol/L NaOH to be neutralised. What is the concentration of the acid?', [num2(va), num2(vb), num2(cb)]),
      answer: ca,
      unit: 'mol/L',
      formula: Formula(r'c_a = \dfrac{c_b V_b}{V_a}', const Quantity('c_a', 'mol/L'), const [Quantity('c_b', 'mol/L'), Quantity('V_b', 'mL'), Quantity('V_a', 'mL')],
          (x) => x[0] * x[1] / x[2],
          example: [cb, vb, va]),
      mistakes: [
        Mistake(cb * va / vb, px('The volumes are swapped. The acid that needed **more** base than its own volume must be more concentrated than the base.')),
        Mistake(cb * vb / (va + vb), px('Divide by the acid volume you started with, not by the total.')),
      ],
      solution: steps([px('At equivalence the moles of acid and base are equal.'), tex(r'c_a = \dfrac{#0 \times #1}{#2} = #3\ \text{mol/L}', [cb, vb, va, ca])]),
    );
  }),
  PracticeTemplate('titration.graph', 'titration', PracticeKind.graph, (r) {
    Curve ph(Titration t) => Curve.fn(t.ph, 50, samples: 300);
    const strong = Titration(weak: false, ca: 0.1, va: 25, cb: 0.1);
    return graphChangeQuestion(
      r,
      prompt: px('The graph shows a strong acid being titrated with NaOH. Which curve would a **weak acid** give, with the same volume and concentration? (Dashed: strong acid.)'),
      xLabel: px('NaOH added'),
      yLabel: 'pH',
      before: ph(strong),
      options: [
        (ph(const Titration(weak: true, ca: 0.1, va: 25, cb: 0.1)), px('It starts higher, has a shorter jump and a buffer region, but the jump is at the same volume.')),
        (ph(const Titration(weak: false, ca: 0.05, va: 25, cb: 0.1)), px('The jump comes at half the volume: that is half as much acid.')),
        (ph(const Titration(weak: true, ca: 0.05, va: 25, cb: 0.1)), px('The shape is right for a weak acid, but the same moles of acid need the same volume of base.')),
        (Curve.fn((v) => 14 - strong.ph(v), 50, samples: 300), px('This starts basic and turns acidic: a base being titrated with an acid.')),
      ],
      solution: px('Weak or strong, every mole of acid needs one mole of NaOH, so the jump is in the same place. The weak acid starts at a higher pH.'),
    );
  }),
  PracticeTemplate(
      'titration.indicator',
      'titration',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px('Ethanoic acid is titrated with NaOH. The pH at equivalence is about 8.7. Which indicator is best?'),
            correct: Choice(px('Phenolphthalein (changes at pH 8.2–10)'), why: px('Its colour change falls right on the steep part of the curve.')),
            wrong: [
              Choice(px('Methyl orange (changes at pH 3.1–4.4)'), why: px('It would change while most of the acid is still there.')),
              Choice(px('Bromothymol blue (changes at pH 6.0–7.6)'), why: px('Usable, but not the best: it starts to change a little too early, before the steep part.')),
              Choice(px('Any of them: they all show when it is neutral'), why: px('Each changes at its own pH, and this equivalence point is not at pH 7.')),
            ],
            solution: px('Choose an indicator whose range lies on the steep jump, around the pH at equivalence.'),
          )),

  // ───────────────────────────── Galvanic cells ─────────────────────────────
  PracticeTemplate('cell.voltage', 'cell', PracticeKind.calculation, (r) {
    final pair = ([...Metal.values]..shuffle(r)).take(2).toList()..sort((a, b) => a.e0.compareTo(b.e0));
    final an = pair[0], ca = pair[1], e = ca.e0 - an.e0;
    String v(double x) => '${x > 0 ? '+' : '−'}${x.abs().toStringAsFixed(2)}';
    return numberQuestion(
      prompt: px('What is the standard voltage of a cell made from {0} (E° = {1} V) and {2} (E° = {3} V)?', [an.fullName.toLowerCase(), v(an.e0), ca.fullName.toLowerCase(), v(ca.e0)]),
      answer: e,
      unit: 'V',
      relTolerance: 0.01,
      formula: Formula(r'E^\circ = E^\circ_\text{cathode} - E^\circ_\text{anode}', const Quantity(r'E^\circ', 'V'),
          const [Quantity(r'E^\circ_\text{cathode}', 'V'), Quantity(r'E^\circ_\text{anode}', 'V')], (x) => x[0] - x[1],
          example: [ca.e0, an.e0]),
      mistakes: [
        Mistake(ca.e0 + an.e0, px('You added the two potentials. Subtract: cathode minus anode. Watch out when the anode is negative.')),
        Mistake(-e, px('A working cell has a positive voltage. The metal with the **higher** potential is the cathode.')),
      ],
      solution: steps([
        px('The higher potential is the cathode: {0}.', [ca.fullName.toLowerCase()]),
        '\$E^\\circ = ${v(ca.e0).replaceAll('−', '-')} - (${v(an.e0).replaceAll('−', '-')}) = ${e.toStringAsFixed(2)}\\ \\text{V}\$',
      ]),
    );
  }),
  PracticeTemplate('cell.nernst', 'cell', PracticeKind.calculation, (r) {
    final d = 1 + r.nextInt(4);
    final q = math.pow(10, d).toDouble();
    final e = 1.10 - 0.0592 / 2 * d;
    return numberQuestion(
      prompt: px('A zinc–copper cell has E° = 1.10 V and n = 2. What voltage does it give at 25 °C when Q = {0}?', [num2(q)]),
      answer: e,
      unit: 'V',
      relTolerance: 0.005,
      formula: Formula(r'E = E^\circ - \dfrac{0.0592}{n}\log_{10} Q', const Quantity('E', 'V'), const [Quantity(r'E^\circ', 'V'), Quantity('n'), Quantity('Q')],
          (x) => x[0] - 0.0592 / x[1] * log10(x[2]),
          example: [1.10, 2, q]),
      mistakes: [
        Mistake(1.10 + 0.0592 / 2 * d, px('Wrong direction: more product than reactant (Q > 1) makes the voltage **lower**.')),
        Mistake(1.10 - 0.0592 * d, px('You forgot to divide by n = 2, the number of electrons.')),
      ],
      solution: tex(r'E = 1.10 - \dfrac{0.0592}{2} \times #0 = #1\ \text{V}', [d, e]),
    );
  }),
  PracticeTemplate(
      'cell.anode',
      'cell',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px('In a zinc–copper cell, what happens at the zinc electrode?'),
            correct: Choice(px('Zinc atoms lose electrons and dissolve'), why: px('Zinc has the lower potential, so it is the anode, where oxidation happens.')),
            wrong: [
              Choice(px('Zinc ions gain electrons and the electrode grows'), why: px('Gaining electrons is reduction, and that happens at the copper cathode.')),
              Choice(px('Electrons flow into the zinc from the wire'), why: px('They flow the other way: out of the zinc, through the wire, to the copper.')),
              Choice(px('Nothing: it only conducts the current'), why: px('The zinc itself is the fuel. It gets thinner as the cell runs.')),
            ],
            solution: px('Oxidation at the anode: zinc atoms leave as ions, and the electrons go round the wire to the cathode.'),
          )),
];
