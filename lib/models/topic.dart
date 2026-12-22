import 'package:flutter/material.dart';

import '../widgets/tex.dart';

enum Track { atoms, reactions, matter, solutions }

extension TrackInfo on Track {
  IconData get icon => switch (this) {
        Track.atoms => Icons.blur_circular_outlined,
        Track.reactions => Icons.local_fire_department_outlined,
        Track.matter => Icons.thermostat_outlined,
        Track.solutions => Icons.science_outlined,
      };
}

/// Education levels, from 1 (junior high) to 4 (advanced university).
const levelNames = ['Junior high', 'High school', 'University', 'Advanced university'];

String levelLabel(int level) => levelNames[(level - 1).clamp(0, 3)];

/// One variable of a formula (or one input a piece of code needs).
class Variable {
  const Variable(this.symbol, this.name, this.unit, this.meaning);
  final String symbol;
  final String name;
  final String unit;
  final String meaning;
}

/// One line of a code example, with an optional plain-English explanation.
class CodeLine {
  const CodeLine(this.code, [this.note]);
  final String code;
  final String? note;
}

class CodeExample {
  const CodeExample({
    required this.title,
    required this.language,
    required this.lines,
    this.inputs = const [],
    this.tips = const [],
  });

  final String title;
  final String language;
  final List<CodeLine> lines;

  /// Variables / values the code needs before it can run.
  final List<Variable> inputs;
  final List<String> tips;

  String get source => lines.map((l) => l.code).join('\n');
}

class Topic {
  const Topic({
    required this.id,
    required this.track,
    required this.title,
    required this.summary,
    required this.icon,
    required this.level,
    required this.formulas,
    required this.variables,
    required this.tryThis,
    required this.builder,
    this.realWorld,
    this.code,
    this.keywords = const [],
    this.assumptions = const [],
  });

  final String id;
  final Track track;
  final String title;
  final String summary;
  final IconData icon;
  final int level;
  final List<String> formulas;
  final List<Variable> variables;
  final List<String> tryThis;
  final WidgetBuilder builder;
  final String? realWorld;
  final CodeExample? code;
  final List<String> keywords;

  /// What the formulas and the lab leave out or simplify, so students know where the model stops being true.
  final List<String> assumptions;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      title,
      summary,
      ...formulas.map(texToPlain),
      ...keywords,
      for (final v in variables) '${v.symbol} ${v.name}',
    ].join(' ').toLowerCase();
    return q.split(RegExp(r'\s+')).every(haystack.contains);
  }
}
