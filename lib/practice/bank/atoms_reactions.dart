import 'dart:math' as math;

import '../../chem/chemistry.dart';
import '../../chem/elements.dart';
import '../../chem/equation.dart';
import '../../chem/periodic.dart';
import '../builders.dart';
import '../question.dart';

final atomQuestions = <PracticeTemplate>[
  // ───────────────────────────── Build an atom ─────────────────────────────
  PracticeTemplate('atom.neutrons', 'atom', PracticeKind.calculation, (r) {
    final z = 3 + r.nextInt(18);
    final el = elements[z - 1];
    final a = r.pick(el.stable);
    return numberQuestion(
      prompt: px('An atom of {0} has {1} protons and a mass number of {2}. How many neutrons does it have?', [el.name.toLowerCase(), z, a]),
      answer: (a - z).toDouble(),
      unit: '',
      relTolerance: 0.001,
      formula: Formula(r'N = A - Z', const Quantity('N'), const [Quantity('A'), Quantity('Z')], (x) => x[0] - x[1], example: [a.toDouble(), z.toDouble()]),
      mistakes: [
        Mistake((a + z).toDouble(), px('You added. The mass number already includes the protons, so take them **away**.')),
        Mistake(a.toDouble(), px('That is the mass number: protons **and** neutrons together.')),
      ],
      solution: steps([px(r'The mass number counts protons and neutrons: $A = Z + N$.'), tex(r'N = #0 - #1 = #2', [a, z, a - z])]),
    );
  }),
  PracticeTemplate('atom.charge', 'atom', PracticeKind.calculation, (r) {
    final (z, e) = r.pick([(3, 2), (11, 10), (12, 10), (13, 10), (19, 18), (20, 18), (8, 10), (9, 10), (16, 18), (17, 18), (7, 10)]);
    return numberQuestion(
      prompt: px('A particle has {0} protons and {1} electrons. What is its charge? (Use − for negative.)', [z, e]),
      answer: (z - e).toDouble(),
      unit: '',
      relTolerance: 0.001,
      formula: Formula(r'\text{charge} = Z - e', const Quantity(r'\text{charge}'), const [Quantity('Z'), Quantity('e')], (x) => x[0] - x[1],
          example: [z.toDouble(), e.toDouble()]),
      mistakes: [Mistake((e - z).toDouble(), px('Right size, wrong sign. Protons are positive, so more protons than electrons gives a **positive** charge.'))],
      solution: steps([px('Each proton counts +1 and each electron −1. Neutrons have no charge.'), tex(r'\text{charge} = #0 - #1 = #2', [z, e, z - e])]),
    );
  }),
  PracticeTemplate(
      'atom.isotope',
      'atom',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px('Carbon-12 and carbon-14 are both carbon. What is different about them?'),
            correct: Choice(px('The number of neutrons'), why: px('Both have 6 protons. Carbon-12 has 6 neutrons and carbon-14 has 8.')),
            wrong: [
              Choice(px('The number of protons'), why: px('Then they would be different elements. Carbon always has 6 protons.')),
              Choice(px('The number of electrons'), why: px('A different number of electrons makes an ion, not an isotope.')),
              Choice(px('The number of shells'), why: px('Neutral atoms of both have the same 6 electrons, in the same two shells.')),
            ],
            solution: px('Isotopes are atoms of one element (same protons) with different numbers of neutrons.'),
          )),

  // ───────────────────────────── Periodic table ─────────────────────────────
  PracticeTemplate('periodic.type', 'periodic', PracticeKind.theory, (r) {
    final e = r.pick(periodicTable.where((e) => e.z <= 56 && e.z != 1).toList());
    final others = ElementType.values.where((t) => t != e.type && t != ElementType.unknown).toList()..shuffle(r);
    return choiceQuestion(
      r,
      prompt: px('What type of element is {0} ({1})?', [e.name.toLowerCase(), e.symbol]),
      correct: Choice(px(e.type.title), why: px(e.type.about)),
      wrong: [for (final t in others.take(3)) Choice(px(t.title), why: px('Those are found here: {0}.', [t.where.toLowerCase()]))],
      solution: px('{0} is in column {1}, row {2}. {3}', [e.name, e.group!, e.period, e.type.trick]),
    );
  }),
  PracticeTemplate('periodic.symbol', 'periodic', PracticeKind.theory, (r) {
    final old = memoryTricks.firstWhere((m) => !m.sentence).words;
    final (s, word) = r.pick(old);
    final e = elementBySymbol[s]!;
    final others = periodicTable.where((x) => x.symbol != s && x.z <= 86 && (x.name[0] == e.name[0] || old.any((o) => o.$1 == x.symbol))).toList()..shuffle(r);
    return choiceQuestion(
      r,
      prompt: px('What is the symbol for {0}?', [e.name.toLowerCase()]),
      correct: Choice(s, why: px('It comes from the old name {0}.', [word])),
      wrong: [for (final x in others.take(3)) Choice(x.symbol, why: px('That is {0}.', [x.name.toLowerCase()]))],
      solution: px('{0} is {1}, from the old name {2}.', [e.name, s, word]),
    );
  }),
  PracticeTemplate('periodic.family', 'periodic', PracticeKind.theory, (r) {
    final families = [
      for (final t in [ElementType.alkali, ElementType.alkalineEarth, ElementType.halogen, ElementType.noble])
        // Not helium: it has 2 outer electrons, the rest of its column 8.
        periodicTable.where((e) => e.type == t && e.z <= 56 && e.z != 2).toList(),
    ];
    final f = r.pick(families);
    final two = ([...f]..shuffle(r)).take(2).toList();
    final a = two[0], b = two[1];
    final others = periodicTable.where((e) => e.z <= 56 && e.group != a.group).toList()..shuffle(r);
    return choiceQuestion(
      r,
      prompt: px('Which element behaves most like {0}?', [a.name.toLowerCase()]),
      correct: Choice(px(b.name), why: px('Both are in column {0}, so they have the same number of outer electrons.', [a.group!])),
      wrong: [
        for (final e in others.take(3))
          Choice(px(e.name), why: px('It is in column {0}, and {1} is in column {2}.', [e.group!, a.name.toLowerCase(), a.group!])),
      ],
      solution: px('Elements in one column are a family. {0} and {1} are both {2}.', [a.name, b.name.toLowerCase(), a.type.title.toLowerCase()]),
    );
  }),
  PracticeTemplate('periodic.outer', 'periodic', PracticeKind.calculation, (r) {
    final e = r.pick(periodicTable.where((e) => e.group != null && e.group! >= 13 && e.z != 2 && e.z <= 54).toList());
    final g = e.group!;
    return numberQuestion(
      prompt: px('{0} is in column {1} of the periodic table. How many outer electrons does it have?', [e.name, g]),
      answer: (g - 10).toDouble(),
      unit: '',
      relTolerance: 0.001,
      formula: Formula(r'n = \text{column} - 10', const Quantity('n'), const [Quantity(r'\text{column}')], (x) => x[0] - 10, example: [g.toDouble()]),
      mistakes: [
        Mistake(g.toDouble(), px('That is the column number. For columns 13 to 18, take away the 10 middle columns.')),
        Mistake((18 - g).toDouble(), px('That is how many are **missing** from a full shell of 8.')),
      ],
      solution: tex(r'#0 - 10 = #1', [g, g - 10]),
    );
  }),

  // ───────────────────────────── Shapes ─────────────────────────────
  PracticeTemplate(
      'shapes.water',
      'shapes',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px(r'Why is $\text{H}_2\text{O}$ bent, while $\text{CO}_2$ is straight?'),
            correct: Choice(px('Oxygen in water has two lone pairs that push the bonds together'),
                why: px('Four electron domains spread out in a tetrahedron. Two are lone pairs, so the two bonds form a bent shape.')),
            wrong: [
              Choice(px('Hydrogen atoms are lighter than oxygen atoms'), why: px('Mass does not set the shape. The repulsion between electron pairs does.')),
              Choice(px('The two hydrogen atoms attract each other'), why: px('They do not form a bond. The angle comes from electron pairs pushing apart.')),
              Choice(px('Water has more bonds than carbon dioxide'),
                  why: px('Both central atoms are joined to two others. The difference is the lone pairs on the centre.')),
            ],
            solution: px('Count domains on the central atom. O in water: 2 bonds + 2 lone pairs = 4, so bent. C in carbon dioxide: 2 bonds + 0 lone pairs = 2, so linear.'),
          )),
  PracticeTemplate('shapes.name', 'shapes', PracticeKind.theory, (r) {
    const all = [
      ('BF_3', 3, 0, 'Trigonal planar', 'Three domains spread out flat, 120° apart.'),
      ('CH_4', 4, 0, 'Tetrahedral', 'Four domains get furthest apart at the corners of a tetrahedron.'),
      ('NH_3', 3, 1, 'Trigonal pyramidal', 'Four domains, but one is a lone pair, so the three bonds make a low pyramid.'),
      ('SF_6', 6, 0, 'Octahedral', 'Six domains point up, down and four ways around, all at 90°.'),
      ('XeF_4', 4, 2, 'Square planar', 'Six domains. The two lone pairs sit opposite each other, leaving a flat square.'),
    ];
    final q = r.pick(all);
    final others = [...all]..remove(q);
    others.shuffle(r);
    return choiceQuestion(
      r,
      prompt: px(r'The central atom of $\mathrm{{0}}$ has {1} bonded atoms and {2} lone pairs. What shape is the molecule?', [q.$1, q.$2, q.$3]),
      correct: Choice(px(q.$4), why: px(q.$5)),
      wrong: [
        for (final o in others.take(3))
          Choice(px(o.$4), why: px('That is the shape for {0} bonded atoms and {1} lone pairs.', [o.$2, o.$3])),
      ],
      solution: px('{0} bonds + {1} lone pairs = {2} domains. {3}', [q.$2, q.$3, q.$2 + q.$3, q.$5]),
    );
  }),

  // ───────────────────────────── Orbitals ─────────────────────────────
  PracticeTemplate('orbitals.energy', 'orbitals', PracticeKind.calculation, (r) {
    final n = 2 + r.nextInt(3), z = 1 + r.nextInt(3);
    final ion = const ['H', 'He⁺', 'Li²⁺'][z - 1];
    final e = 13.6 * z * z / (n * n);
    return numberQuestion(
      prompt: px('How much energy, in eV, does it take to remove the electron from {0} (Z = {1}) when it is in the level n = {2}?', [ion, z, n]),
      answer: e,
      unit: 'eV',
      formula: Formula(r'E = 13.6\,\dfrac{Z^2}{n^2}', const Quantity('E', 'eV'), const [Quantity('Z'), Quantity('n')], (x) => 13.6 * x[0] * x[0] / (x[1] * x[1]),
          example: [z.toDouble(), n.toDouble()]),
      mistakes: [
        Mistake(13.6 * z * z / n, px(r'The level is **squared**: divide by $n^2$, not by $n$.')),
        Mistake(13.6 * z * z * n * n, px(r'You multiplied by $n^2$. Higher levels are held more loosely, so divide.')),
        if (z > 1) Mistake(13.6 * z / (n * n), px(r'The nuclear charge is squared too: use $Z^2$.')),
      ],
      solution: steps([px('The electron sits at a negative energy. Removing it takes exactly that much energy.'), tex(r'E = 13.6 \times \dfrac{#0^2}{#1^2} = #2\ \text{eV}', [z, n, e])]),
    );
  }),
  PracticeTemplate('orbitals.nodes', 'orbitals', PracticeKind.theory, (r) {
    final (name, n, l) = r.pick([('3s', 3, 0), ('3p', 3, 1), ('2s', 2, 0), ('4s', 4, 0), ('4p', 4, 1)]);
    final nodes = n - l - 1;
    return choiceQuestion(
      r,
      prompt: px('How many **radial** nodes (empty shells inside the cloud) does a {0} orbital have?', [name]),
      correct: Choice('$nodes', why: px(r'Radial nodes $= n - l - 1$, and here $n = {0}$, $l = {1}$.', [n, l])),
      wrong: [
        for (final w in [0, 1, 2, 3, 4].where((w) => w != nodes).take(3))
          Choice('$w', why: w == n - 1 ? px('That counts every node, including the flat angular ones.') : px(r'Use $n - l - 1$, with l = 0 for s and 1 for p.')),
      ],
      solution: tex(r'n - l - 1 = #0 - #1 - 1 = #2', [n, l, nodes]),
    );
  }),
];

final reactionQuestions = <PracticeTemplate>[
  // ───────────────────────────── Balancing ─────────────────────────────
  PracticeTemplate('balancing.coefficient', 'balancing', PracticeKind.calculation, (r) {
    // CₙH₂ₙ₊₂ + (3n+1)/2 O₂ → n CO₂ + (n+1) H₂O, for odd n so that the O₂ coefficient is whole.
    final n = r.pick([1, 3, 5, 7]);
    final h = 2 * n + 2, o2 = (3 * n + 1) / 2;
    final fuel = n == 1 ? r'\text{CH}_4' : '\\text{C}_{$n}\\text{H}_{$h}';
    return numberQuestion(
      prompt: '${px('One molecule of this fuel burns completely to carbon dioxide and water:')}\n\n'
          '\$\$$fuel + ?\\,\\text{O}_2 \\to ?\\,\\text{CO}_2 + ?\\,\\text{H}_2\\text{O}\$\$\n\n'
          '${px('How many molecules of oxygen does it need?')}',
      answer: o2,
      unit: '',
      relTolerance: 0.001,
      formula: Formula(r'x = \dfrac{2a + b}{2}', const Quantity('x'), const [Quantity('a'), Quantity('b')], (x) => (2 * x[0] + x[1]) / 2,
          example: [n.toDouble(), n + 1.0]),
      mistakes: [
        Mistake(2 * o2, px('That is the number of oxygen **atoms**. Each molecule brings two.')),
        Mistake((2 * n + h) / 2, px('Check the hydrogen again: each water molecule uses two hydrogen atoms.')),
      ],
      hint: px('Balance carbon first, then hydrogen, and count the oxygen last.'),
      solution: steps([
        px('Carbon: {0} atoms, so a = {0} carbon dioxide. Hydrogen: {1} atoms, two per water, so b = {2} water.', [n, h, n + 1]),
        px('Oxygen atoms needed: 2 × {0} + {1} = {2}. Two in each molecule:', [n, n + 1, 3 * n + 1]),
        tex(r'x = \dfrac{#0}{2} = #1', [3 * n + 1, o2]),
      ]),
    );
  }),
  PracticeTemplate(
      'balancing.subscript',
      'balancing',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px(
                r'To balance $\text{H}_2 + \text{O}_2 \to \text{H}_2\text{O}$, a student writes $\text{H}_2 + \text{O}_2 \to \text{H}_2\text{O}_2$. The atoms now match. What is wrong?'),
            correct: Choice(px('They changed the product into a different substance'),
                why: px('The formula with two oxygens is hydrogen peroxide, a bleach, not water. Only the numbers in front may change.')),
            wrong: [
              Choice(px('Nothing: the equation is balanced'), why: px('It balances, but it no longer describes making water.')),
              Choice(px('There are too many hydrogen atoms'), why: px('There are two on each side. The atoms do match.')),
              Choice(px('Oxygen must be written as single atoms'), why: px('Oxygen gas really is made of pairs of atoms.')),
            ],
            solution: tex(r'2\,\text{H}_2 + \text{O}_2 \to 2\,\text{H}_2\text{O}'),
          )),

  PracticeTemplate('balancing.which', 'balancing', PracticeKind.theory, (r) {
    final p = r.pick(reactionPresets.where((p) => p.level < 2).toList());
    final e = p.equation;
    String write(List<int> k) {
      String side(int from, int to) => [for (var i = from; i < to; i++) '${k[i] == 1 ? '' : '${k[i]} '}${e.all[i]}'].join(' + ');
      return '${side(0, e.left.length)} → ${side(e.left.length, k.length)}';
    }

    // Wrong answers: one number changed, never balanced by accident.
    final wrong = <String, List<int>>{};
    final ones = List.filled(e.all.length, 1);
    if (!e.balanced(ones)) wrong[write(ones)] = ones;
    while (wrong.length < 3) {
      final k = [...e.answer];
      final i = r.nextInt(k.length);
      k[i] = math.max(1, k[i] + r.pick([-1, 1, 2]));
      if (!e.balanced(k)) wrong[write(k)] = k;
    }
    return choiceQuestion(
      r,
      prompt: px('{0}. Which equation is balanced?', [p.title]),
      correct: Choice(write(e.answer), why: px('Every element has the same number of atoms on both sides.')),
      wrong: [
        for (final w in wrong.entries)
          if (e.tally(w.value).entries.firstWhere((x) => x.value.$1 != x.value.$2) case final bad)
            Choice(w.key, why: px('Count {0}: {1} on the left, but {2} on the right.', [bad.key, bad.value.$1, bad.value.$2])),
      ],
      solution: '${write(e.answer)}\n\n${[for (final t in e.tally(e.answer).entries) '${t.key}: ${t.value.$1} = ${t.value.$2}'].join(', ')}',
    );
  }),

  // ───────────────────────────── Moles ─────────────────────────────
  PracticeTemplate('limiting.moles', 'limiting', PracticeKind.calculation, (r) {
    final (name, molar) = r.pick([('water', 18.0), ('carbon dioxide', 44.0), ('table salt (NaCl)', 58.4), ('glucose', 180.2), ('oxygen gas', 32.0)]);
    final m = r.between(20, 240, 10);
    return numberQuestion(
      prompt: px('How many moles are there in {0} g of {1}? Its molar mass is {2} g/mol.', [num2(m), name, num2(molar, 4)]),
      answer: m / molar,
      unit: 'mol',
      formula: Formula(r'n = \dfrac{m}{M}', const Quantity('n', 'mol'), const [Quantity('m', 'g'), Quantity('M', 'g/mol')], (x) => x[0] / x[1], example: [m, molar]),
      mistakes: [
        Mistake(m * molar, px(r'You multiplied. Dividing the mass by the mass of one mole tells you how many moles: $n = m/M$.')),
        Mistake(molar / m, px(r'You divided the wrong way round: it is $n = m/M$.')),
      ],
      solution: tex(r'n = \dfrac{#0\ \text{g}}{#1\ \text{g/mol}} = #2\ \text{mol}', [m, molar, m / molar]),
    );
  }),
  PracticeTemplate('limiting.product', 'limiting', PracticeKind.calculation, (r) {
    final h2 = r.between(1, 9, 1);
    final o2 = r.pick([1.0, 2.0, 3.0, 4.0].where((o) => (2 * o - h2).abs() > 0.5).toList());
    final made = math.min(h2, 2 * o2);
    final hLimits = h2 < 2 * o2;
    return numberQuestion(
      prompt: px(r'{0} mol of hydrogen and {1} mol of oxygen react: $2\,\text{H}_2 + \text{O}_2 \to 2\,\text{H}_2\text{O}$. How many moles of water form at most?', [num2(h2), num2(o2)]),
      answer: made,
      unit: 'mol',
      formula: Formula(r'n = 2\,\min\!\left(\dfrac{n_1}{2}, n_2\right)', const Quantity('n', 'mol'), const [Quantity('n_1', 'mol'), Quantity('n_2', 'mol')],
          (x) => 2 * math.min(x[0] / 2, x[1]),
          example: [h2, o2]),
      mistakes: [
        Mistake(math.max(h2, 2 * o2), px('You used the reactant that is left over. The one that runs out **first** decides.')),
        Mistake(h2 + o2, px('Moles don\'t simply add up. Follow the ratio in the equation: 2 to 1 to 2.')),
      ],
      solution: steps([
        px('Hydrogen could make {0} mol of water; oxygen could make 2 × {1} = {2} mol.', [num2(h2), num2(o2), num2(2 * o2)]),
        px('{0} gives less, so it is limiting: {1} mol of water.', [hLimits ? px('Hydrogen') : px('Oxygen'), num2(made)]),
      ]),
    );
  }),
  PracticeTemplate('limiting.graph', 'limiting', PracticeKind.graph, (r) {
    double made(double x) => math.min(x, 5);
    return graphChangeQuestion(
      r,
      prompt: px('A fixed amount of magnesium reacts with more and more oxygen. The graph shows the magnesium oxide made. How does it look with **twice as much magnesium**? (Dashed: before.)'),
      xLabel: px('oxygen added'),
      yLabel: px('product'),
      before: Curve.fn(made, 12),
      options: [
        (Curve.fn((x) => math.min(x, 10), 12), px('While oxygen is limiting nothing changes. The flat part comes twice as late and is twice as high.')),
        (Curve.fn((x) => math.min(2 * x, 10), 12), px('At first oxygen is the limiting reactant, so extra magnesium cannot make the start steeper.')),
        (Curve.fn((x) => math.min(2 * x, 5), 12), px('The flat height is set by the magnesium, so with twice as much it must double.')),
        (Curve.fn((x) => x * 10 / 12, 12), px('The amount of magnesium is still limited, so the line has to go flat once it is used up.')),
      ],
      solution: px('The slope is set by the oxygen and the flat height by the magnesium. Only the flat height changes.'),
    );
  }),

  // ───────────────────────────── Rates ─────────────────────────────
  PracticeTemplate('rates.halflife', 'rates', PracticeKind.calculation, (r) {
    final k = r.pick([0.01, 0.02, 0.035, 0.05, 0.08, 0.1, 0.2]);
    return numberQuestion(
      prompt: px('A first-order reaction has a rate constant k = {0} s⁻¹. What is its half-life?', [num2(k)]),
      answer: math.ln2 / k,
      unit: 's',
      formula: Formula(r't_{1/2} = \dfrac{\ln 2}{k}', const Quantity(r't_{1/2}', 's'), const [Quantity('k', 's⁻¹')], (x) => math.ln2 / x[0], example: [k]),
      mistakes: [
        Mistake(1 / k, px(r'You used $1/k$. That is the time to fall to 37 %. For half, multiply by $\ln 2 = 0.693$.')),
        Mistake(math.ln2 * k, px('You multiplied by k. A bigger k means a faster reaction, so a **shorter** half-life: divide.')),
        Mistake(0.5 / k, px('Halving is not a straight line in time. Use ln 2 = 0.693 instead of 0.5.')),
      ],
      solution: tex(r't_{1/2} = \dfrac{0.693}{#0\ \text{s}^{-1}} = #1\ \text{s}', [k, math.ln2 / k]),
    );
  }),
  PracticeTemplate('rates.temperature', 'rates', PracticeKind.graph, (r) {
    return graphChangeQuestion(
      r,
      prompt: px('The graph shows a reactant being used up. How does it look at a **higher temperature**, with the same starting amount? (Dashed: before.)'),
      xLabel: px('time'),
      yLabel: '[A]',
      before: Curve.fn((t) => 4 * math.exp(-0.25 * t), 10),
      options: [
        (Curve.fn((t) => 4 * math.exp(-0.7 * t), 10), px('Same start, but it falls faster: k is bigger when it is hotter.')),
        (Curve.fn((t) => 4 * math.exp(-0.1 * t), 10), px('This is slower. More molecules have enough energy when hot, so the reaction speeds up.')),
        (Curve.fn((t) => 7 * math.exp(-0.25 * t), 10), px('This starts with more reactant. Temperature changes the speed, not the starting amount.')),
        (Curve.fn((t) => 1.5 + 2.5 * math.exp(-0.7 * t), 10), px('This one stops early with reactant left over. Here the reaction still runs to the end.')),
      ],
      solution: px(r'$k = A e^{-E_a/RT}$ grows with temperature, so the curve starts at the same point and drops more steeply.'),
    );
  }),
  PracticeTemplate(
      'rates.catalyst',
      'rates',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px('How does a catalyst make a reaction faster?'),
            correct: Choice(px('It offers a route with a lower activation energy'), why: px('More collisions then have enough energy, at the same temperature.')),
            wrong: [
              Choice(px('It gives the molecules more energy'), why: px('That is what heating does. A catalyst lowers the barrier instead.')),
              Choice(px('It makes the products more stable'), why: px('The energies of reactants and products stay the same. Only the barrier changes.')),
              Choice(px('It is used up to push the reaction along'), why: px('A catalyst comes out unchanged and can be used again.')),
            ],
            solution: px('A catalyst lowers the activation energy, is not used up, and does not change where the reaction ends.'),
          )),

  // ───────────────────────────── Equilibrium ─────────────────────────────
  PracticeTemplate('equilibrium.k', 'equilibrium', PracticeKind.calculation, (r) {
    final n2o4 = r.between(0.1, 0.8, 0.1), no2 = r.between(0.02, 0.09, 0.01);
    return numberQuestion(
      prompt: px(
          r'For $\text{N}_2\text{O}_4 \rightleftharpoons 2\,\text{NO}_2$ at equilibrium, $[\text{N}_2\text{O}_4] = {0}$ and $[\text{NO}_2] = {1}$ mol/L. What is K?',
          [num2(n2o4), num2(no2)]),
      answer: no2 * no2 / n2o4,
      unit: '',
      formula: Formula(r'K = \dfrac{[\text{NO}_2]^2}{[\text{N}_2\text{O}_4]}', const Quantity('K'),
          const [Quantity(r'[\text{NO}_2]', 'mol/L'), Quantity(r'[\text{N}_2\text{O}_4]', 'mol/L')], (x) => x[0] * x[0] / x[1],
          example: [no2, n2o4]),
      mistakes: [
        Mistake(no2 / n2o4, px('You forgot the power. The coefficient 2 in the equation becomes a square.')),
        Mistake(n2o4 / (no2 * no2), px('Upside down: products go on top, reactants underneath.')),
        Mistake(2 * no2 / n2o4, px('The coefficient is a **power**, not a multiplier: square the concentration.')),
      ],
      solution: tex(r'K = \dfrac{#0^2}{#1} = #2', [no2, n2o4, no2 * no2 / n2o4]),
    );
  }),
  PracticeTemplate(
      'equilibrium.shift',
      'equilibrium',
      PracticeKind.theory,
      (r) => choiceQuestion(
            r,
            prompt: px(r'$\text{N}_2\text{O}_4 \rightleftharpoons 2\,\text{NO}_2$ is at equilibrium. You squeeze it into a smaller volume. Which way does it shift?'),
            correct: Choice(px(r'Towards $\text{N}_2\text{O}_4$'), why: px('Two gas molecules become one, which partly undoes the rise in pressure.')),
            wrong: [
              Choice(px(r'Towards $\text{NO}_2$'), why: px('That would make even more gas molecules and raise the pressure further.')),
              Choice(px('It does not shift, because K has not changed'), why: px('K is the same, but Q is not: squeezing raises Q above K, so the mixture has to adjust.')),
              Choice(px('It does not shift, because both concentrations rise equally'), why: px('The brown gas is squared in Q, so Q does change.')),
            ],
            solution: px('Halving the volume doubles both concentrations, so Q becomes 2² / 2 = 2 times K. With Q > K, the reaction runs backwards.'),
          )),
  PracticeTemplate('equilibrium.graph', 'equilibrium', PracticeKind.graph, (r) {
    return graphChangeQuestion(
      r,
      prompt: px('The graph shows a product building up until equilibrium. How does it look with a **catalyst**? (Dashed: before.)'),
      xLabel: px('time'),
      yLabel: px('product'),
      before: Curve.fn((t) => 4 * (1 - math.exp(-0.35 * t)), 14),
      options: [
        (Curve.fn((t) => 4 * (1 - math.exp(-1.1 * t)), 14), px('The same final level, reached sooner. A catalyst speeds up both directions equally.')),
        (Curve.fn((t) => 6 * (1 - math.exp(-0.35 * t)), 14), px('A higher level would need a different K, and a catalyst cannot change K.')),
        (Curve.fn((t) => 6 * (1 - math.exp(-1.1 * t)), 14), px('Faster is right, but the final level must stay the same.')),
        (Curve.fn((t) => 4 * (1 - math.exp(-0.15 * t)), 14), px('This is slower. A catalyst makes the mixture reach equilibrium sooner.')),
      ],
      solution: px('A catalyst lowers the barrier for both directions. Equilibrium comes sooner, at the same place.'),
    );
  }),
  PracticeTemplate('equilibrium.temperature', 'equilibrium', PracticeKind.theory, (r) {
    final hot = No2Equilibrium.kc(350), cold = No2Equilibrium.kc(298.15);
    assert(hot > cold);
    return choiceQuestion(
      r,
      prompt: px(r'Splitting $\text{N}_2\text{O}_4$ into brown $\text{NO}_2$ takes in heat. What happens to a sealed tube of the mixture in hot water?'),
      correct: Choice(px('It gets browner, and K gets bigger'), why: px('Heating favours the direction that takes in heat, and temperature is the one thing that changes K.')),
      wrong: [
        Choice(px('It gets browner, but K stays the same'), why: px('The colour is right. But a change of temperature does change K.')),
        Choice(px('It gets paler, and K gets smaller'), why: px('That is what cooling does.')),
        Choice(px('Nothing, because the tube is sealed'), why: px('No gas escapes, but the two gases can still turn into each other.')),
      ],
      solution: px('Treat heat like a reactant: adding it pushes an endothermic reaction forwards.'),
    );
  }),
];
