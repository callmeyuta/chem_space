import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'data/topics.dart';
import 'l10n/app_language.dart';
import 'practice/practice_save.dart';
import 'practice/practice_screen.dart';
import 'practice/practice_store.dart';
import 'screens/home_screen.dart';
import 'screens/topic_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Flutter's web version hides the page from screen readers until a hidden
  // "Enable accessibility" button is pressed. Turn it on from the start.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  runApp(const ChemSpaceApp());
}

class ChemSpaceApp extends StatefulWidget {
  const ChemSpaceApp({super.key, this.language, this.practice});

  /// Start in this language instead of the link / saved / device language (used by tests).
  final AppLanguage? language;

  /// The student's practice history, saved in this browser (tests pass their own).
  final PracticeStore? practice;

  @override
  State<ChemSpaceApp> createState() => _ChemSpaceAppState();
}

class _ChemSpaceAppState extends State<ChemSpaceApp> {
  // English for now; see AppLanguage.available.
  late final LanguageController _language = LanguageController(widget.language);

  static ThemeData _theme(Brightness brightness) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0D9488), brightness: brightness),
      );

  // Practice questions remember what the student got wrong, so it can come back first,
  // and keep that between visits in this browser only.
  late final PracticeStore _practice = widget.practice ?? PracticeStore(saver: browserPracticeSaver());

  @override
  void dispose() {
    _language.dispose();
    if (widget.practice == null) _practice.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LanguageScope(
      controller: _language,
      child: PracticeScope(store: _practice, child: _app()),
    );
  }

  Widget _app() {
    return MaterialApp(
      title: 'Chem Space',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      // Every topic has its own address, e.g. https://…/#/topic/ph, so teachers
      // can link students straight to one lab.
      // https://…/#/practice opens the practice page directly.
      onGenerateRoute: (settings) => _topicRoute(settings.name) ?? _practiceRoute(settings.name) ?? _homeRoute(),
      // Opening a topic link directly still puts Home underneath, so "back" works.
      onGenerateInitialRoutes: (initial) {
        final page = _topicRoute(initial) ?? _practiceRoute(initial);
        return [_homeRoute(), if (page != null) page];
      },
    );
  }

  static Route<void>? _practiceRoute(String? name) => name == '/practice'
      ? MaterialPageRoute(settings: const RouteSettings(name: '/practice'), builder: (_) => const PracticeScreen())
      : null;

  static Route<void> _homeRoute() => MaterialPageRoute(settings: const RouteSettings(name: '/'), builder: (_) => const HomeScreen());

  static Route<void>? _topicRoute(String? name) {
    if (name == null || !name.startsWith('/topic/')) return null;
    final id = name.substring('/topic/'.length);
    for (final t in topics) {
      if (t.id == id) return MaterialPageRoute(settings: RouteSettings(name: name), builder: (_) => TopicScreen(topic: t));
    }
    return null;
  }
}
