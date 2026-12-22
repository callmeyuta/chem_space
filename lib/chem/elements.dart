import 'package:flutter/material.dart';

/// One of the first 20 elements, which is as far as the simple shell model goes.
class ChemElement {
  const ChemElement(this.symbol, this.name, this.stable);
  final String symbol;
  final String name;

  /// Mass numbers that do not decay (or so slowly that nobody would notice).
  final List<int> stable;
}

/// Index 0 is hydrogen (Z = 1).
const elements = <ChemElement>[
  ChemElement('H', 'Hydrogen', [1, 2]),
  ChemElement('He', 'Helium', [3, 4]),
  ChemElement('Li', 'Lithium', [6, 7]),
  ChemElement('Be', 'Beryllium', [9]),
  ChemElement('B', 'Boron', [10, 11]),
  ChemElement('C', 'Carbon', [12, 13]),
  ChemElement('N', 'Nitrogen', [14, 15]),
  ChemElement('O', 'Oxygen', [16, 17, 18]),
  ChemElement('F', 'Fluorine', [19]),
  ChemElement('Ne', 'Neon', [20, 21, 22]),
  ChemElement('Na', 'Sodium', [23]),
  ChemElement('Mg', 'Magnesium', [24, 25, 26]),
  ChemElement('Al', 'Aluminium', [27]),
  ChemElement('Si', 'Silicon', [28, 29, 30]),
  ChemElement('P', 'Phosphorus', [31]),
  ChemElement('S', 'Sulfur', [32, 33, 34, 36]),
  ChemElement('Cl', 'Chlorine', [35, 37]),
  ChemElement('Ar', 'Argon', [36, 38, 40]),
  ChemElement('K', 'Potassium', [39, 41]),
  ChemElement('Ca', 'Calcium', [40, 42, 43, 44, 46, 48]),
];

/// Electrons in each shell for up to 20 electrons: 2, 8, 8, 2.
List<int> electronShells(int electrons) {
  final shells = <int>[];
  var left = electrons;
  for (final room in const [2, 8, 8, 2]) {
    if (left <= 0) break;
    final here = left < room ? left : room;
    shells.add(here);
    left -= here;
  }
  return shells;
}

/// The usual colours of model kits (hydrogen white, oxygen red, nitrogen blue…).
Color atomColor(String symbol) => switch (symbol) {
      'H' => const Color(0xFFF1F5F9),
      'C' => const Color(0xFF475569),
      'N' => const Color(0xFF3B82F6),
      'O' => const Color(0xFFEF4444),
      'F' || 'Cl' => const Color(0xFF4ADE80),
      'S' => const Color(0xFFFACC15),
      'P' => const Color(0xFFFB923C),
      'Br' => const Color(0xFFB45309),
      'Fe' => const Color(0xFFD97706),
      'Mg' => const Color(0xFF86EFAC),
      'B' => const Color(0xFFFDBA9A),
      'Xe' => const Color(0xFF22D3EE),
      'Na' || 'K' || 'Li' => const Color(0xFFA78BFA),
      'I' => const Color(0xFF9333EA),
      'Ca' => const Color(0xFF34D399),
      'Al' => const Color(0xFFCBD5E1),
      'Zn' => const Color(0xFF7DD3FC),
      'Cu' => const Color(0xFFC2703D),
      _ => const Color(0xFFA8A29E),
    };

/// Text that stays readable on [atomColor].
Color onAtom(String symbol) =>
    atomColor(symbol).computeLuminance() > 0.35 ? const Color(0xFF0F172A) : const Color(0xFFFFFFFF);

/// "+", "2+", "−"… as chemists write an ion's charge; empty when neutral.
String chargeText(int q) => q == 0 ? '' : '${q.abs() == 1 ? '' : q.abs()}${q > 0 ? '+' : '−'}';
