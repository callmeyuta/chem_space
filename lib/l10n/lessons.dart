import '../models/topic.dart';
import 'app_language.dart';

/// The translatable words of one lesson. Lists follow the English order in
/// lib/data/*topics.dart; a list whose length no longer matches (the English
/// was edited) falls back to English until it is re-translated.
class LessonText {
  const LessonText({
    required this.title,
    required this.summary,
    this.tryThis = const [],
    this.realWorld,
    this.assumptions = const [],
    this.variables = const [],
    this.code,
  });

  final String title;
  final String summary;
  final List<String> tryThis;
  final String? realWorld;
  final List<String> assumptions;

  /// (name, meaning) for each variable, in the English order. Symbols and units are not translated.
  final List<(String, String)> variables;
  final CodeText? code;
}

class CodeText {
  const CodeText({required this.title, this.notes = const {}, this.inputs = const [], this.tips = const []});
  final String title;

  /// Line index (0-based) → explanation. Code itself is never translated.
  final Map<int, String> notes;

  /// Meaning of each input, in the English order (names and types stay as in the code).
  final List<String> inputs;
  final List<String> tips;
}

/// Lesson translations by language, then topic id. Empty until Chem Space is translated.
const Map<AppLanguage, Map<String, LessonText>> lessonTranslations = {};

/// Whether [topic] has a translation in [lang] (English always counts as translated).
bool isTranslated(Topic topic, AppLanguage lang) =>
    lang == AppLanguage.en || lessonTranslations[lang]?[topic.id] != null;

List<T> _sameLength<T>(List<T> translated, List<T> english) =>
    translated.length == english.length ? translated : english;

/// [topic] with its words in [lang]; anything not translated stays in English.
Topic localizeTopic(Topic topic, AppLanguage lang) {
  final l = lessonTranslations[lang]?[topic.id];
  if (l == null) return topic;

  final vars = l.variables.length == topic.variables.length
      ? [
          for (final (i, v) in topic.variables.indexed)
            Variable(v.symbol, l.variables[i].$1, v.unit, l.variables[i].$2),
        ]
      : topic.variables;

  CodeExample? code = topic.code;
  final c = l.code;
  if (code != null && c != null) {
    final english = code;
    code = CodeExample(
      title: c.title,
      language: english.language,
      lines: [
        for (final (i, line) in english.lines.indexed)
          CodeLine(line.code, (line.note ?? '').isEmpty ? line.note : (c.notes[i] ?? line.note)),
      ],
      inputs: c.inputs.length == english.inputs.length
          ? [
              for (final (i, v) in english.inputs.indexed) Variable(v.symbol, v.name, v.unit, c.inputs[i]),
            ]
          : english.inputs,
      tips: _sameLength(c.tips, english.tips),
    );
  }

  return Topic(
    id: topic.id,
    track: topic.track,
    title: l.title,
    summary: l.summary,
    icon: topic.icon,
    level: topic.level,
    formulas: topic.formulas,
    variables: vars,
    tryThis: _sameLength(l.tryThis, topic.tryThis),
    builder: topic.builder,
    realWorld: topic.realWorld == null ? null : (l.realWorld ?? topic.realWorld),
    code: code,
    keywords: topic.keywords,
    assumptions: _sameLength(l.assumptions, topic.assumptions),
  );
}
