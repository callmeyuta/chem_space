/// Reading, checking and balancing chemical equations.
library;

import 'dart:math' as math;

import 'periodic.dart';

/// Why an equation can't be used, in words for the student.
class EquationError implements Exception {
  const EquationError(this.message);
  final String message;
  @override
  String toString() => message;
}

const _sub = '₀₁₂₃₄₅₆₇₈₉';

/// "H2O" → "H₂O".
String prettyFormula(String f) => f.replaceAllMapped(RegExp(r'\d'), (m) => _sub[int.parse(m[0]!)]);

/// Atoms in a formula such as Ca(OH)2 or Fe₂O₃.
Map<String, int> parseFormula(String formula) {
  final f = formula.replaceAllMapped(RegExp('[$_sub]'), (m) => '${_sub.indexOf(m[0]!)}');
  var i = 0;

  int number() {
    final start = i;
    while (i < f.length && RegExp(r'\d').hasMatch(f[i])) {
      i++;
    }
    if (start == i) return 1;
    final n = int.tryParse(f.substring(start, i)) ?? 0;
    if (n < 1 || n > 99) throw EquationError('In "$formula", use small numbers from 1 to 99.');
    return n;
  }

  Map<String, int> group(int depth) {
    final m = <String, int>{};
    while (i < f.length) {
      if (f[i] == '(') {
        i++;
        final inner = group(depth + 1);
        if (i >= f.length) throw EquationError('A bracket in "$formula" is never closed.');
        i++; // ')'
        final n = number();
        inner.forEach((e, v) => m[e] = (m[e] ?? 0) + v * n);
      } else if (f[i] == ')') {
        if (depth == 0) throw EquationError('There is a ")" too many in "$formula".');
        break;
      } else {
        final hit = RegExp(r'[A-Z][a-z]?').matchAsPrefix(f, i);
        if (hit == null) {
          throw EquationError(RegExp(r'[a-z]').hasMatch(f[i])
              ? 'In "$formula", start every element with a capital letter: Co is cobalt, CO is carbon and oxygen.'
              : '"${f[i]}" can\'t be used in a formula here.');
        }
        final e = hit[0]!;
        if (!elementBySymbol.containsKey(e)) throw EquationError('There is no element "$e". Check the capital letters in "$formula".');
        i = hit.end;
        m[e] = (m[e] ?? 0) + number();
      }
    }
    if (m.isEmpty) throw EquationError('Part of "$formula" is empty.');
    return m;
  }

  final m = group(0);
  if (m.values.fold(0, (a, b) => a + b) > 60) throw EquationError('"$formula" has too many atoms to draw here.');
  return m;
}

/// One hint: what to look at, and the number that fixes it.
class BalanceHint {
  const BalanceHint(this.species, this.number, this.text);
  final int species, number;
  final String text;
}

class Equation {
  Equation._(this.left, this.right) : atoms = [for (final f in [...left, ...right]) parseFormula(f)] {
    answer = _solve();
  }

  /// Formulas with subscripts, e.g. "H₂O".
  final List<String> left, right;
  final List<Map<String, int>> atoms;

  /// The smallest whole numbers that balance it.
  late final List<int> answer;

  List<String> get all => [...left, ...right];

  /// Accepts "H2 + O2 -> H2O", also with =, → or ⟶, and with numbers in front (they are ignored).
  factory Equation.parse(String text) {
    final sides = text.split(RegExp(r'-+>|=+>?|→|⟶|⇌'));
    if (sides.length != 2) throw const EquationError('Write both sides with an arrow between them, like H2 + O2 -> H2O.');
    List<String> side(String s) => [
          for (final part in s.split('+'))
            if (part.trim().replaceFirst(RegExp(r'^\d+\s*'), '') case final f)
              f.isEmpty ? throw const EquationError('Something is missing next to a + or the arrow.') : prettyFormula(f.replaceAll(RegExp(r'\s'), '')),
        ];
    final l = side(sides[0]), r = side(sides[1]);
    if (l.length + r.length > 6) throw const EquationError('This lab has room for six substances at most.');
    if ({...l, ...r}.length < l.length + r.length) throw const EquationError('The same substance appears twice.');
    return Equation._(l, r);
  }

  /// element → (atoms on the left, atoms on the right).
  Map<String, (int, int)> tally(List<int> k) {
    final m = <String, (int, int)>{};
    for (final (i, a) in atoms.indexed) {
      a.forEach((e, n) {
        final (l, r) = m[e] ?? (0, 0);
        m[e] = i < left.length ? (l + k[i] * n, r) : (l, r + k[i] * n);
      });
    }
    return m;
  }

  bool balanced(List<int> k) => tally(k).values.every((v) => v.$1 == v.$2);

  /// Elements in the order that is easiest to balance: metals, other elements, hydrogen, oxygen last.
  List<String> get order {
    int rank(String e) => switch (e) {
          'O' => 3,
          'H' => 2,
          _ => switch (elementBySymbol[e]!.type) {
              ElementType.nonmetal || ElementType.halogen || ElementType.noble || ElementType.metalloid => 1,
              _ => 0,
            },
        };
    final list = tally(List.filled(atoms.length, 1)).keys.toList();
    final at = {for (final (i, e) in list.indexed) e: i};
    return list..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : at[a]! - at[b]!);
  }

  /// The next useful step from [k], or null when it is solved. Following the hints always ends at [answer].
  BalanceHint? hint(List<int> k) {
    final names = all;
    for (final (i, n) in k.indexed) {
      if (n > answer[i]) {
        return BalanceHint(
            i,
            answer[i],
            balanced(k)
                ? 'It balances, but every number can be divided further. Make the $n in front of ${names[i]} into ${answer[i]}.'
                : 'The $n in front of ${names[i]} is more than you need. Try ${answer[i]}.');
      }
    }
    final t = tally(k);
    for (final e in order) {
      final (l, r) = t[e]!;
      if (l == r) continue;
      // Prefer the side that is short of atoms, and there the substance with fewest other elements.
      final options = [for (var i = 0; i < k.length; i++) if (k[i] < answer[i] && atoms[i].containsKey(e)) i];
      final short = [for (final i in options) if ((i < left.length) == (l < r)) i];
      final pool = short.isNotEmpty ? short : options;
      final i = pool.reduce((a, b) => atoms[b].length < atoms[a].length ? b : a);
      return BalanceHint(i, answer[i], 'Look at $e: $l on the left, $r on the right. Put ${answer[i]} in front of ${names[i]}.');
    }
    return null;
  }

  /// Exact elimination with whole numbers: one row per element, one column per substance.
  List<int> _solve() {
    final els = {for (final a in atoms) ...a.keys};
    for (final e in els) {
      final l = atoms.take(left.length).any((a) => a.containsKey(e)), r = atoms.skip(left.length).any((a) => a.containsKey(e));
      if (l != r) throw EquationError('$e is only on the ${l ? 'left' : 'right'}. Atoms can\'t appear or vanish.');
    }
    final n = atoms.length;
    final rows = [
      for (final e in els) [for (var i = 0; i < n; i++) BigInt.from((i < left.length ? 1 : -1) * (atoms[i][e] ?? 0))],
    ];
    final pivots = <int>[]; // pivots[r] = column
    var row = 0;
    for (var col = 0; col < n && row < rows.length; col++) {
      final p = rows.indexWhere((x) => x[col] != BigInt.zero, row);
      if (p < 0) continue;
      final swap = rows[row];
      rows[row] = rows[p];
      rows[p] = swap;
      for (var r = 0; r < rows.length; r++) {
        if (r == row || rows[r][col] == BigInt.zero) continue;
        final a = rows[row][col], b = rows[r][col];
        final next = [for (var c = 0; c < n; c++) rows[r][c] * a - rows[row][c] * b];
        final g = next.fold(BigInt.zero, (x, y) => x.gcd(y));
        rows[r] = g > BigInt.one ? [for (final x in next) x ~/ g] : next;
      }
      pivots.add(col);
      row++;
    }
    final free = [for (var c = 0; c < n; c++) if (!pivots.contains(c)) c];
    const impossible = EquationError('No whole numbers can balance this. Check the formulas.');
    if (free.isEmpty) throw impossible;
    if (free.length > 1) throw const EquationError('This can be balanced in many different ways, so it is really two or more reactions mixed together.');
    var scale = BigInt.one;
    for (final (r, c) in pivots.indexed) {
      final d = rows[r][c].abs();
      scale = scale ~/ scale.gcd(d) * d;
    }
    final x = List.filled(n, BigInt.zero);
    x[free.single] = scale;
    for (final (r, c) in pivots.indexed) {
      x[c] = -rows[r][free.single] * scale ~/ rows[r][c];
    }
    if (x.any((v) => v <= BigInt.zero)) throw impossible;
    final g = x.reduce((a, b) => a.gcd(b));
    final out = [for (final v in x) (v ~/ g).toInt()];
    if (out.reduce(math.max) > 40) throw const EquationError('This needs numbers above 40, which is too many molecules to draw.');
    return out;
  }
}

class ReactionPreset {
  ReactionPreset(this.title, this.level, String text, this.note) : equation = Equation.parse(text);
  final String title;

  /// 0 easy, 1 medium, 2 hard.
  final int level;
  final Equation equation;
  final String note;
}

final reactionPresets = <ReactionPreset>[
  ReactionPreset('Water', 0, 'H2 + O2 -> H2O', 'Fuel cells and some rockets run on this.'),
  ReactionPreset('Ammonia', 0, 'N2 + H2 -> NH3', 'The first step in making fertiliser.'),
  ReactionPreset('Table salt', 0, 'Na + Cl2 -> NaCl', 'A metal that explodes in water and a poisonous gas make something you eat.'),
  ReactionPreset('Burning magnesium', 0, 'Mg + O2 -> MgO', 'The blinding white light in fireworks and flares.'),
  ReactionPreset('Hydrogen peroxide', 0, 'H2O2 -> H2O + O2', 'Why peroxide fizzes on a cut.'),
  ReactionPreset('Burning methane', 1, 'CH4 + O2 -> CO2 + H2O', 'The blue flame of a gas cooker.'),
  ReactionPreset('Rusting', 1, 'Fe + O2 -> Fe2O3', 'Simplified: real rust also holds water.'),
  ReactionPreset('Zinc in acid', 1, 'Zn + HCl -> ZnCl2 + H2', 'A classic way to make hydrogen in a school lab.'),
  ReactionPreset('Thermite', 1, 'Fe2O3 + Al -> Al2O3 + Fe', 'So hot that it welds railway tracks. Never try it yourself.'),
  ReactionPreset('Iron from ore', 1, 'Fe2O3 + CO -> Fe + CO2', 'What happens inside a blast furnace.'),
  ReactionPreset('Neutralising acid', 1, 'NaOH + H2SO4 -> Na2SO4 + H2O', 'An acid and a base make a salt and water.'),
  ReactionPreset('Oxygen from a solid', 1, 'KClO3 -> KCl + O2', 'Matches carry their own oxygen this way.'),
  ReactionPreset('Burning propane', 2, 'C3H8 + O2 -> CO2 + H2O', 'Camping stoves and barbecues.'),
  ReactionPreset('Photosynthesis', 2, 'CO2 + H2O -> C6H12O6 + O2', 'How plants make sugar with sunlight.'),
  ReactionPreset('Burning octane', 2, 'C8H18 + O2 -> CO2 + H2O', 'Octane is one of the liquids in petrol.'),
  ReactionPreset('Burning ammonia', 2, 'NH3 + O2 -> NO + H2O', 'A step in making nitric acid.'),
  ReactionPreset('Aluminium in acid', 2, 'Al + H2SO4 -> Al2(SO4)3 + H2', 'Tip: treat SO₄ as one block that never breaks up.'),
  ReactionPreset('Copper in nitric acid', 2, 'Cu + HNO3 -> Cu(NO3)2 + NO + H2O', 'The hardest one here. Dilute acid turns blue from the copper.'),
];
