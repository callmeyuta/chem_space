import 'dart:math' as math;

import 'question.dart';

extension RandomPick on math.Random {
  T pick<T>(List<T> items) => items[nextInt(items.length)];

  /// A value from [from] to [to] in steps of [step], e.g. between(2, 10, 0.5).
  double between(num from, num to, num step) {
    final n = ((to - from) / step).round();
    return (from + step * nextInt(n + 1)).toDouble();
  }
}

/// Inline LaTeX with numbers: `#0`, `#1`… are replaced by [values] written with [num2].
/// (Numbers go in as `#n`, not `{n}`, because TeX braces like `\frac{1}{2}` would clash.)
String tex(String source, [List<num> values = const []]) => '\$${_fill(source, values)}\$';

/// Display (centred) LaTeX, same rules as [tex].
String texBlock(String source, [List<num> values = const []]) => '\$\$${_fill(source, values)}\$\$';

String _fill(String s, List<num> values) {
  for (var i = values.length - 1; i >= 0; i--) {
    s = s.replaceAll('#$i', num2(values[i]));
  }
  return s;
}

/// Solution steps, one paragraph each.
String steps(List<String> parts) => parts.join('\n\n');

double deg(double d) => d * math.pi / 180;
double toDeg(double r) => r * 180 / math.pi;

/// A multiple-choice question with the choices shuffled. [correct] is always one of them.
PracticeQuestion choiceQuestion(
  math.Random r, {
  required String prompt,
  required Choice correct,
  required List<Choice> wrong,
  required String solution,
  Sketch? figure,
}) {
  final all = [correct, ...wrong]..shuffle(r);
  return PracticeQuestion(
    prompt: prompt,
    figure: figure,
    answer: ChoiceAnswer(all, all.indexOf(correct)),
    solution: solution,
  );
}

/// "How would the graph change?": the figure shows [before]; each choice shows [before]
/// dashed and one candidate solid, all on the same axes. The first option is the right one.
PracticeQuestion graphChangeQuestion(
  math.Random r, {
  required String prompt,
  required String xLabel,
  required String yLabel,
  required Curve before,
  required List<(Curve after, String why)> options,
  required String solution,
}) {
  final all = [before, for (final o in options) o.$1];
  var yMin = 0.0, yMax = 0.0, xMax = 0.0;
  for (final c in all) {
    for (final p in c.points) {
      yMin = math.min(yMin, p.y);
      yMax = math.max(yMax, p.y);
      xMax = math.max(xMax, p.x);
    }
  }
  final pad = (yMax - yMin) * 0.08;
  Sketch sketch(List<Curve> curves) => Sketch(
        xLabel: xLabel,
        yLabel: yLabel,
        curves: curves,
        xMax: xMax,
        yMin: yMin < 0 ? yMin - pad : 0,
        yMax: yMax + pad,
      );
  final dashedBefore = Curve(before.points, dashed: true, highlight: false);
  return choiceQuestion(
    r,
    prompt: prompt,
    figure: sketch([before]),
    correct: Choice('', sketch: sketch([dashedBefore, options.first.$1]), why: options.first.$2),
    wrong: [
      for (final o in options.skip(1)) Choice('', sketch: sketch([dashedBefore, o.$1]), why: o.$2)
    ],
    solution: solution,
  );
}

/// A calculation with known wrong answers.
PracticeQuestion numberQuestion({
  required String prompt,
  required double answer,
  required String unit,
  required String solution,
  List<Mistake> mistakes = const [],
  String? hint,
  double relTolerance = 0.025,
  Formula? formula,
}) =>
    PracticeQuestion(
      prompt: prompt,
      answer: NumberAnswer(answer, unit: unit, mistakes: mistakes, relTolerance: relTolerance),
      solution: solution,
      hint: hint,
      formulas: [if (formula != null) formula],
    );
