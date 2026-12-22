/// Marks a piece of lab text (a slider name, a result label, words drawn on a canvas) and fills
/// `{0}`, `{1}`… from [args]. Chem Space ships in English for now; because every string already goes
/// through here, a translation table can be looked up in this one place later.
String tl(String english, [List<Object?> args = const []]) {
  var text = english;
  for (var i = 0; i < args.length; i++) {
    text = text.replaceAll('{$i}', '${args[i]}');
  }
  return text;
}
