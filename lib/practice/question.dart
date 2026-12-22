import 'dart:math' as math;

import '../l10n/tr.dart';

/// The kinds of practice.
enum PracticeKind { graph, calculation, theory }

/// Practice text with `{0}`, `{1}`… filled in. It may hold `$…$` LaTeX.
String px(String english, [List<Object?> args = const []]) => tl(english, args);

/// A number written the way a student would: up to [sig] significant figures, no trailing zeros.
String num2(num v, [int sig = 3]) {
  if (v == 0) return '0';
  if (v.isNaN || v.isInfinite) return '—';
  final digits = math.max(0, sig - 1 - (math.log(v.abs()) / math.ln10).floor());
  var s = v.toStringAsFixed(math.min(digits, 8));
  if (s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  return s;
}

/// A curve on a small sketch graph.
class Curve {
  const Curve(this.points, {this.dashed = false, this.highlight = true});

  /// Samples [f] on 0..[xMax] (or [xMin]..[xMax]).
  factory Curve.fn(double Function(double x) f, double xMax,
      {double xMin = 0, bool dashed = false, bool highlight = true, int samples = 80}) {
    final pts = <math.Point<double>>[];
    for (var i = 0; i <= samples; i++) {
      final x = xMin + (xMax - xMin) * i / samples;
      final y = f(x);
      if (y.isFinite) pts.add(math.Point(x, y));
    }
    return Curve(pts, dashed: dashed, highlight: highlight);
  }

  final List<math.Point<double>> points;

  /// Dashed grey = how it was before the change.
  final bool dashed;
  final bool highlight;
}

/// A small graph used in graph questions: the figure, and each answer choice.
class Sketch {
  const Sketch({required this.xLabel, required this.yLabel, required this.curves, this.xMax, this.yMin, this.yMax});
  final String xLabel;
  final String yLabel;
  final List<Curve> curves;

  /// Fixed axis ranges, so every choice of one question is drawn to the same scale.
  final double? xMax;
  final double? yMin;
  final double? yMax;

  Sketch withCurves(List<Curve> c) => Sketch(xLabel: xLabel, yLabel: yLabel, curves: c, xMax: xMax, yMin: yMin, yMax: yMax);
}

/// One answer choice: text, a sketch, or both. [why] explains it when picked.
class Choice {
  const Choice(this.text, {this.sketch, required this.why});
  final String text;
  final Sketch? sketch;
  final String why;
}

/// A wrong number a student often gets, and what went wrong.
class Mistake {
  const Mistake(this.value, this.message);
  final double value;
  final String message;
}

sealed class Answer {
  const Answer();
}

class ChoiceAnswer extends Answer {
  const ChoiceAnswer(this.choices, this.correct);
  final List<Choice> choices;
  final int correct;
}

class NumberAnswer extends Answer {
  const NumberAnswer(this.value, {this.unit = '', this.relTolerance = 0.025, this.mistakes = const []});
  final double value;
  final String unit;

  /// Accepted relative error (2.5 % by default, so sensible rounding passes).
  final double relTolerance;
  final List<Mistake> mistakes;

  bool accepts(double x, [double? target]) {
    final t = target ?? value;
    return (x - t).abs() <= relTolerance * t.abs() + 1e-9;
  }
}

/// One quantity in a [Formula]: its LaTeX symbol, the unit it is typed in, and an optional
/// [preset] for constants such as g, so the student doesn't have to type them.
class Quantity {
  const Quantity(this.symbol, [this.unit = '', this.preset]);
  final String symbol;
  final String unit;
  final double? preset;
}

/// The formula a calculation question uses, for the calculator under the question: the student
/// types the numbers in and sees the result. [compute] takes the inputs in their shown units and
/// gives the result in its shown unit (doing any unit conversion itself).
class Formula {
  const Formula(this.tex, this.result, this.inputs, this.compute, {this.example});

  /// The whole equation in LaTeX, e.g. R = \dfrac{v_0^2 \sin 2\theta}{g}.
  final String tex;
  final Quantity result;
  final List<Quantity> inputs;
  final double Function(List<double> x) compute;

  /// The question's own numbers in the order of [inputs]. Not shown: tests use it to prove the
  /// formula gives the question's answer.
  final List<double>? example;
}

/// One practice question, made fresh from a [PracticeTemplate] with new numbers each time.
class PracticeQuestion {
  const PracticeQuestion({
    required this.prompt,
    required this.answer,
    required this.solution,
    this.figure,
    this.hint,
    this.formulas = const [],
  });

  /// The formula(s) the question uses, for the calculator under it.
  final List<Formula> formulas;

  /// Markdown with `$…$` LaTeX.
  final String prompt;
  final Answer answer;

  /// Worked solution, shown on request after a wrong try or after a right one.
  final String solution;
  final Sketch? figure;

  /// A nudge shown after the first wrong try when the mistake wasn't recognised.
  final String? hint;
}

/// A question pattern for one lesson.
class PracticeTemplate {
  const PracticeTemplate(this.id, this.topicId, this.kind, this.make);

  /// Stable id, e.g. "projectile.range", used to remember the student's results.
  final String id;
  final String topicId;
  final PracticeKind kind;
  final PracticeQuestion Function(math.Random r) make;
}

/// The result of checking one try.
class Feedback {
  const Feedback({required this.correct, required this.message, this.recognised = false});
  final bool correct;

  /// Markdown + LaTeX: why it's right, or what went wrong.
  final String message;

  /// True when the app recognised the specific mistake (not just "not quite").
  final bool recognised;
}

/// Reads "12.5", "12,5", "1.2e3", "−3" or "1/9".
double? parseAnswer(String text) {
  var t = text.trim().replaceAll(' ', '').replaceAll('−', '-').replaceAll('×10^', 'e').replaceAll('x10^', 'e');
  if (t.isEmpty) return null;
  final frac = RegExp(r'^(-?[\d.]+)/([\d.]+)$').firstMatch(t);
  if (frac != null) {
    final a = double.tryParse(frac[1]!), b = double.tryParse(frac[2]!);
    return a == null || b == null || b == 0 ? null : a / b;
  }
  if (t.contains(',') && !t.contains('.')) t = t.replaceAll(',', '.');
  return double.tryParse(t);
}

/// Checks a number. Known mistakes first, then a units / powers-of-ten check, then the sign.
Feedback checkNumber(NumberAnswer a, double x) {
  if (a.accepts(x)) {
    return Feedback(correct: true, message: px('Correct!'));
  }
  for (final m in a.mistakes) {
    if (a.accepts(x, m.value)) return Feedback(correct: false, message: m.message, recognised: true);
  }
  if (a.value != 0 && x != 0) {
    final ratio = x / a.value;
    for (final p in [-9, -6, -3, -2, -1, 1, 2, 3, 6, 9]) {
      final f = math.pow(10, p).toDouble();
      if ((ratio - f).abs() <= a.relTolerance * f) {
        return Feedback(
          correct: false,
          recognised: true,
          message: px(
              'Your number is {0} times too {1}. The method looks right: check your units (for example mL vs L, g vs kg, J vs kJ).',
              [num2(p > 0 ? f : 1 / f), p > 0 ? px('big') : px('small')]),
        );
      }
    }
    if (a.accepts(-x)) {
      return Feedback(
          correct: false, recognised: true, message: px('The size is right but the sign is wrong. Check which way is positive.'));
    }
  }
  return Feedback(correct: false, message: px('Not quite. Check each step and try again.'));
}

Feedback checkChoice(ChoiceAnswer a, int picked) {
  final why = a.choices[picked].why;
  return picked == a.correct
      ? Feedback(correct: true, message: '${px('Correct!')} $why')
      : Feedback(correct: false, message: why, recognised: true);
}
