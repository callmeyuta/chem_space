/// The whole periodic table: names, positions, types, and ways to remember them.
library;

enum ElementType {
  alkali('Alkali metals', 'Column 1, but not hydrogen', 'Soft, light and very reactive metals. They fizz or explode in water, so they are kept under oil.',
      'One outer electron, and they can\'t wait to give it away. The further down, the wilder.'),
  alkalineEarth('Alkaline earth metals', 'Column 2', 'Reactive metals, but calmer than column 1. Found in bones, shells and chalk.',
      '"Earth" metals: calcium is in limestone, and magnesium and calcium are in the ground you walk on.'),
  transition('Transition metals', 'The low block in the middle', 'Strong, shiny metals that conduct well. Many make colourful compounds.',
      'Think of coins, tools and jewellery: copper, iron, silver, gold.'),
  otherMetal('Other metals', 'Under the staircase, on the right of the block', 'Softer metals with lower melting points, such as tin and lead.',
      'Think of the kitchen and the workshop: aluminium foil, tin cans, solder.'),
  metalloid('Metalloids', 'Along the staircase', 'In between metals and nonmetals. Some conduct a little, which is why computer chips are made of silicon.',
      'They sit on the staircase because they can\'t decide which side to be on.'),
  nonmetal('Reactive nonmetals', 'Upper right, plus hydrogen', 'Poor conductors, and many are gases. Living things are mostly made of them.',
      'CHNOPS ("chin-ops"): carbon, hydrogen, nitrogen, oxygen, phosphorus, sulfur build your body. Add selenium.'),
  halogen('Halogens', 'Column 17', 'Very reactive nonmetals that make salts with metals. Chlorine cleans pools.',
      '"Halogen" means salt-maker. They are one electron short of a full shell and grab it from others.'),
  noble('Noble gases', 'Column 18, the right edge', 'Gases that hardly react with anything. They glow in signs.',
      'Like nobles in a castle, they don\'t mix with others: their outer shell is already full.'),
  lanthanide('Lanthanides', 'Upper of the two loose rows', 'Shiny metals used in strong magnets, screens and lasers.',
      'The row is named after its first element, lanthanum.'),
  actinide('Actinides', 'Lower of the two loose rows', 'All radioactive. Uranium and plutonium are used in nuclear power.',
      'Named after actinium. "Actinides are radio-ACTIve."'),
  unknown('Not known yet', 'End of the bottom row', 'Only a few atoms were ever made, and they fell apart too quickly to test their chemistry.',
      'If it is at the very end of the table, nobody has had enough of it to find out.');

  const ElementType(this.title, this.where, this.about, this.trick);
  final String title, where, about, trick;
}

const _symbols = 'H He Li Be B C N O F Ne Na Mg Al Si P S Cl Ar K Ca Sc Ti V Cr Mn Fe Co Ni Cu Zn Ga Ge As Se Br Kr '
    'Rb Sr Y Zr Nb Mo Tc Ru Rh Pd Ag Cd In Sn Sb Te I Xe Cs Ba La Ce Pr Nd Pm Sm Eu Gd Tb Dy Ho Er Tm Yb Lu '
    'Hf Ta W Re Os Ir Pt Au Hg Tl Pb Bi Po At Rn Fr Ra Ac Th Pa U Np Pu Am Cm Bk Cf Es Fm Md No Lr '
    'Rf Db Sg Bh Hs Mt Ds Rg Cn Nh Fl Mc Lv Ts Og';

const _names = 'Hydrogen Helium Lithium Beryllium Boron Carbon Nitrogen Oxygen Fluorine Neon Sodium Magnesium Aluminium '
    'Silicon Phosphorus Sulfur Chlorine Argon Potassium Calcium Scandium Titanium Vanadium Chromium Manganese Iron '
    'Cobalt Nickel Copper Zinc Gallium Germanium Arsenic Selenium Bromine Krypton Rubidium Strontium Yttrium Zirconium '
    'Niobium Molybdenum Technetium Ruthenium Rhodium Palladium Silver Cadmium Indium Tin Antimony Tellurium Iodine Xenon '
    'Caesium Barium Lanthanum Cerium Praseodymium Neodymium Promethium Samarium Europium Gadolinium Terbium Dysprosium '
    'Holmium Erbium Thulium Ytterbium Lutetium Hafnium Tantalum Tungsten Rhenium Osmium Iridium Platinum Gold Mercury '
    'Thallium Lead Bismuth Polonium Astatine Radon Francium Radium Actinium Thorium Protactinium Uranium Neptunium '
    'Plutonium Americium Curium Berkelium Californium Einsteinium Fermium Mendelevium Nobelium Lawrencium Rutherfordium '
    'Dubnium Seaborgium Bohrium Hassium Meitnerium Darmstadtium Roentgenium Copernicium Nihonium Flerovium Moscovium '
    'Livermorium Tennessine Oganesson';

class TableElement {
  const TableElement(this.z, this.symbol, this.name);
  final int z;
  final String symbol, name;

  bool get isF => (z >= 57 && z <= 71) || (z >= 89 && z <= 103);

  int get period => switch (z) { <= 2 => 1, <= 10 => 2, <= 18 => 3, <= 36 => 4, <= 54 => 5, <= 86 => 6, _ => 7 };

  /// Column 1–18, or null for the two loose rows.
  int? get group {
    if (isF) return null;
    if (z == 1) return 1;
    if (z == 2) return 18;
    final first = switch (period) { 2 => 3, 3 => 11, 4 => 19, 5 => 37, 6 => 55, _ => 87 };
    final i = z - first; // 0 for column 1
    if (i < 2) return i + 1;
    return switch (period) { 2 || 3 => i + 11, 4 || 5 => i + 1, _ => i - 13 };
  }

  /// Where it is drawn: column 1–18 and row 1–9 (8 and 9 are the loose rows).
  (int, int) get cell => isF ? (z < 80 ? z - 54 : z - 86, z < 80 ? 8 : 9) : (group!, period);

  ElementType get type {
    if (isF) return z < 80 ? ElementType.lanthanide : ElementType.actinide;
    if (z >= 109 && z != 112) return ElementType.unknown;
    if (const {1, 6, 7, 8, 15, 16, 34}.contains(z)) return ElementType.nonmetal;
    if (const {5, 14, 32, 33, 51, 52}.contains(z)) return ElementType.metalloid;
    return switch (group!) {
      1 => ElementType.alkali,
      2 => ElementType.alkalineEarth,
      17 => ElementType.halogen,
      18 => ElementType.noble,
      <= 12 => ElementType.transition,
      _ => ElementType.otherMetal,
    };
  }

  /// State at 25 °C and normal pressure.
  String get state {
    if (z >= 100) return 'Not known';
    if (const {35, 80}.contains(z)) return 'Liquid';
    if (type == ElementType.noble || const {1, 7, 8, 9, 17}.contains(z)) return 'Gas';
    return 'Solid';
  }

  /// Outer electrons, for the tall columns only, where the rule is simple.
  int? get outer {
    if (z == 2) return 2;
    final g = group;
    if (g == null || (g > 2 && g < 13)) return null;
    return g <= 2 ? g : g - 10;
  }
}

/// Index 0 is hydrogen (Z = 1).
final List<TableElement> periodicTable = () {
  final s = _symbols.split(' '), n = _names.split(' ');
  return [for (var i = 0; i < s.length; i++) TableElement(i + 1, s[i], n[i])];
}();

final Map<String, TableElement> elementBySymbol = {for (final e in periodicTable) e.symbol: e};

/// A sentence (or list of words) whose words stand for elements, in order.
class MemoryTrick {
  const MemoryTrick(this.title, this.words, this.note, {this.sentence = true});
  final String title;
  final List<(String symbol, String word)> words;
  final String note;

  /// False when the words are old names, not a sentence.
  final bool sentence;
}

const memoryTricks = <MemoryTrick>[
  MemoryTrick('Elements 1–10', [
    ('H', 'Hi,'), ('He', 'Henry!'), ('Li', 'Little'), ('Be', 'Betty'), ('B', 'Brown'), //
    ('C', 'Can'), ('N', 'Not'), ('O', 'Open'), ('F', 'Fridges'), ('Ne', 'Neatly.'),
  ], 'Count along on your fingers: the word number is the atomic number. "Open" is word 8, so oxygen is element 8.'),
  MemoryTrick('Elements 11–20', [
    ('Na', 'Naughty'), ('Mg', 'Magpies'), ('Al', 'Always'), ('Si', 'Sing,'), ('P', 'Playing'), //
    ('S', 'Songs'), ('Cl', 'Clearly'), ('Ar', 'Around'), ('K', 'Kind'), ('Ca', 'Cats.'),
  ], 'Start counting at 11. The first eight fill row 3, then potassium and calcium start row 4.'),
  MemoryTrick('Alkali metals', [
    ('Li', 'Little'), ('Na', 'Nasty'), ('K', 'Kids'), ('Rb', 'Rub'), ('Cs', 'Cats\''), ('Fr', 'Fur.'),
  ], 'Read down column 1, under hydrogen. They get more reactive as you go down.'),
  MemoryTrick('Alkaline earth metals', [
    ('Be', 'Betty\'s'), ('Mg', 'Magpies'), ('Ca', 'Can'), ('Sr', 'Sprint'), ('Ba', 'Backwards'), ('Ra', 'Rapidly.'),
  ], 'Read down column 2.'),
  MemoryTrick('Halogens', [
    ('F', 'Fluffy'), ('Cl', 'Clouds'), ('Br', 'Bring'), ('I', 'In'), ('At', 'Atlantic'), ('Ts', 'Tides.'),
  ], 'Read down column 17. Most of their names end in -ine. They get less reactive as you go down. Tennessine is in the column, but its chemistry is not known yet.'),
  MemoryTrick('Noble gases', [
    ('He', 'Heroes'), ('Ne', 'Never'), ('Ar', 'Argue:'), ('Kr', 'Kris,'), ('Xe', 'Xena,'), ('Rn', 'Robin.'),
  ], 'Read down column 18. Except for helium, their names end in -on. Oganesson is below them, but only a few atoms of it were ever made.'),
  MemoryTrick('Metalloids', [
    ('B', 'Boring'), ('Si', 'Sisters'), ('Ge', 'Get'), ('As', 'Assigned'), ('Sb', 'Subtle'), ('Te', 'Tests.'),
  ], 'Walk down the staircase. Metals are on its left, nonmetals on its right.'),
  MemoryTrick('Row 4 transition metals', [
    ('Sc', 'Scary'), ('Ti', 'Tigers'), ('V', 'Very'), ('Cr', 'Creatively'), ('Mn', 'Mend'), //
    ('Fe', 'Fences;'), ('Co', 'Cows'), ('Ni', 'Nibble'), ('Cu', 'Cucumbers'), ('Zn', 'Zenly.'),
  ], 'Elements 21 to 30, left to right. These are the ones you meet most.'),
  MemoryTrick('The seven pairs', [
    ('H', 'Have'), ('N', 'No'), ('F', 'Fear'), ('O', 'Of'), ('I', 'Icy'), ('Cl', 'Clear'), ('Br', 'Brooks.'),
  ], 'These elements go around in pairs: H₂, N₂, F₂, O₂, I₂, Cl₂, Br₂. Remember this when you balance equations.'),
  MemoryTrick('Odd symbols (old names)', [
    ('Na', 'natrium'), ('K', 'kalium'), ('Fe', 'ferrum'), ('Cu', 'cuprum'), ('Ag', 'argentum'), ('Sn', 'stannum'), //
    ('Sb', 'stibium'), ('W', 'wolfram'), ('Au', 'aurum'), ('Hg', 'hydrargyrum'), ('Pb', 'plumbum'),
  ], 'These symbols come from old names. Plumbers are named after plumbum, because pipes were made of lead. Argentina is named after silver.', sentence: false),
];
