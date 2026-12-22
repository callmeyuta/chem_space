import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

/// Renders a LaTeX formula the way textbooks print it.
/// Falls back to plain text if the TeX can't be parsed, so a typo never breaks a page.
class TexText extends StatelessWidget {
  const TexText(this.tex, {super.key, this.style, this.display = false, this.semanticsLabel});

  /// LaTeX source, e.g. r'\tau = I\,\alpha'.
  final String tex;
  final TextStyle? style;

  /// Display style: full-size fractions and integrals (for the formula card).
  final bool display;

  /// What a screen reader says. Defaults to a readable version of [tex].
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final s = style ?? DefaultTextStyle.of(context).style;
    return Semantics(
      label: semanticsLabel ?? texToPlain(tex),
      child: ExcludeSemantics(
        child: Math.tex(
          tex,
          mathStyle: display ? MathStyle.display : MathStyle.text,
          textStyle: s,
          onErrorFallback: (_) => Text(texToPlain(tex), style: s),
        ),
      ),
    );
  }
}

/// A formula that shrinks to fit the width on narrow phones instead of being cut off.
class TexLine extends StatelessWidget {
  const TexLine(this.tex, {super.key, this.style, this.display = true});
  final String tex;
  final TextStyle? style;
  final bool display;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: TexText(tex, style: style, display: display),
      );
}

const _greek = {
  'α': r'\alpha', 'β': r'\beta', 'γ': r'\gamma', 'δ': r'\delta', 'Δ': r'\Delta', 'ε': r'\varepsilon',
  'ζ': r'\zeta', 'η': r'\eta', 'θ': r'\theta', 'λ': r'\lambda', 'μ': r'\mu', 'π': r'\pi', 'ρ': r'\rho',
  'σ': r'\sigma', 'τ': r'\tau', 'φ': r'\varphi', 'ω': r'\omega', 'Ω': r'\Omega', '±': r'\pm',
};

const _subscripts = {
  '₀': '0', '₁': '1', '₂': '2', '₃': '3', '₄': '4', '₅': '5', '₆': '6', '₇': '7', '₈': '8', '₉': '9',
  'ₙ': 'n', 'ₓ': 'x', 'ᵧ': 'y',
};

/// Converts the symbols used in the variable tables and sliders (e.g. "τ_stall", "θ₁*", "q̇", "Kp", "V_CE")
/// into LaTeX ("\tau_{\text{stall}}", "\theta_{1}^{*}", "\dot{q}", "K_{p}", "V_{\text{CE}}").
String symbolToTex(String s) {
  if (s.contains(r'\')) return s; // already LaTeX
  var t = s;
  // Dots over letters (velocity, acceleration).
  t = t.replaceAllMapped(RegExp('(\\w)\u0308'), (m) => '\\ddot{${m[1]}}');
  t = t.replaceAllMapped(RegExp('(\\w)\u0307'), (m) => '\\dot{${m[1]}}');
  t = t.replaceAll('ẍ', r'\ddot{x}').replaceAll('ẋ', r'\dot{x}');
  // Controller gains: Kp → K_p.
  t = t.replaceAllMapped(RegExp(r'\bK([pid])\b'), (m) => 'K_{${m[1]}}');
  // Word subscripts: V_in → V_{\text{in}}, v_A → v_{A}.
  t = t.replaceAllMapped(RegExp(r'_([A-Za-z0-9]+)'),
      (m) => m[1]!.length == 1 ? '_{${m[1]}}' : '_{\\text{${m[1]}}}');
  // Unicode subscripts: θ₁ → θ_{1}.
  t = t.replaceAllMapped(RegExp('[${_subscripts.keys.join()}]+'),
      (m) => '_{${m[0]!.split('').map((c) => _subscripts[c]).join()}}');
  // Multi-letter names like PE, KE, LED are words, not products of variables.
  t = t.replaceAllMapped(RegExp(r'(?<![\\{A-Za-z])([A-Z]{2,})(?![a-z])'), (m) => '\\text{${m[1]}}');
  t = t.replaceAll('*', '^{*}');
  for (final e in _greek.entries) {
    t = t.replaceAll(e.key, '${e.value} ');
  }
  return t.replaceAll(' _', '_').replaceAll(' ^', '^').replaceAll(' )', ')').replaceAll(' ,', ',').trim();
}

/// A rough plain-text reading of TeX, for search and screen readers.
String texToPlain(String tex) {
  var t = tex;
  const words = {
    r'\alpha': 'alpha', r'\beta': 'beta', r'\theta': 'theta', r'\tau': 'tau', r'\lambda': 'lambda',
    r'\omega': 'omega', r'\varphi': 'phi', r'\zeta': 'zeta', r'\eta': 'eta', r'\mu': 'mu', r'\pi': 'pi',
    r'\Delta': 'delta', r'\pm': 'plus or minus', r'\approx': 'approximately', r'\cdot': 'times',
    r'\times': 'times', r'\rightleftharpoons': 'in equilibrium with', r'\to': 'becomes', r'\parallel': 'in parallel with', r'\sqrt': 'square root of',
    r'\int': 'integral of', r'\sin': 'sin', r'\cos': 'cos', r'\arccos': 'arccos', r'\min': 'min', r'\max': 'max',
  };
  for (final e in words.entries) {
    t = t.replaceAll(e.key, ' ${e.value} ');
  }
  t = t.replaceAll(RegExp(r'\\[,;:! ]'), ' '); // spacing commands
  t = t.replaceAllMapped(RegExp(r'\\[dt]?frac\{([^{}]*)\}\{([^{}]*)\}'), (m) => '(${m[1]}) over (${m[2]})');
  t = t.replaceAll(RegExp(r'\\[A-Za-z]+'), ' ');
  t = t.replaceAll(RegExp(r'[{}]'), '').replaceAll('^', ' to the power ').replaceAll('_', ' ');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}
