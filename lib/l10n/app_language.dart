import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';

import 'language_store.dart' as store;
import 'ui_strings.dart';

/// The languages the app speaks, in the order the language menu lists them.
enum AppLanguage {
  id('id', 'Bahasa Indonesia', 'ID'),
  en('en', 'English', 'EN'),
  zh('zh', '简体中文', '中文'),
  ja('ja', '日本語', '日本語'),
  ms('ms', 'Bahasa Melayu', 'MS'),
  ko('ko', '한국어', '한국어');

  const AppLanguage(this.code, this.nativeName, this.shortLabel);

  /// ISO 639-1 code, also used in links: `?lang=id`.
  final String code;

  /// The language's name in that language, so a reader can always find their own.
  final String nativeName;

  /// Compact label for the app bar button.
  final String shortLabel;

  /// The languages offered to students. Add one here once its lessons are translated.
  static const available = [en];

  static AppLanguage? fromCode(String? code) {
    if (code == null) return null;
    final c = code.toLowerCase().split(RegExp('[-_]')).first;
    for (final l in available) {
      if (l.code == c) return l;
    }
    return null;
  }
}

/// The language the labs draw in. Painters have no [BuildContext], so they read
/// this instead; [LanguageController] keeps it up to date.
AppLanguage currentLanguage = AppLanguage.en;

/// Holds the current language. Order of preference on start-up:
/// a `?lang=` link parameter, the reader's last choice, the device language, English.
class LanguageController extends ValueNotifier<AppLanguage> {
  LanguageController([AppLanguage? initial]) : super(initial ?? _startLanguage()) {
    currentLanguage = value;
  }

  static AppLanguage _startLanguage() {
    final fromLink = AppLanguage.fromCode(Uri.base.queryParameters['lang']);
    if (fromLink != null) return fromLink;
    final saved = AppLanguage.fromCode(store.loadSavedLanguage());
    if (saved != null) return saved;
    for (final locale in PlatformDispatcher.instance.locales) {
      final l = AppLanguage.fromCode(locale.languageCode);
      if (l != null) return l;
    }
    return AppLanguage.en;
  }

  void select(AppLanguage language) {
    currentLanguage = language;
    value = language;
    store.saveLanguage(language.code);
  }
}

/// Puts a [LanguageController] above the app. Widgets below rebuild when the language changes.
class LanguageScope extends InheritedNotifier<LanguageController> {
  const LanguageScope({super.key, required LanguageController controller, required super.child})
      : super(notifier: controller);

  static LanguageController? controllerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.notifier;

  static AppLanguage of(BuildContext context) => controllerOf(context)?.value ?? AppLanguage.en;
}

extension LanguageContext on BuildContext {
  /// The current language (English when no [LanguageScope] is above this widget).
  AppLanguage get lang => LanguageScope.of(this);

  /// A UI string in the current language, with `{name}` placeholders filled from [args].
  String tr(String key, [Map<String, Object> args = const {}]) => translate(key, lang, args);
}
