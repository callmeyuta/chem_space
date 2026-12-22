import 'dart:math' as math;

import 'package:chem_space/chem/equation.dart';
import 'package:chem_space/chem/periodic.dart';
import 'package:chem_space/data/topics.dart';
import 'package:chem_space/main.dart';
import 'package:chem_space/practice/practice_store.dart';
import 'package:chem_space/screens/topic_screen.dart';
import 'package:chem_space/visualizers/balance_lab.dart';
import 'package:chem_space/widgets/controls.dart';
import 'package:chem_space/widgets/tex.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void screen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('home lists every topic and search filters', (tester) async {
    screen(tester, const Size(1400, 3000));
    await tester.pumpWidget(const ChemSpaceApp());
    expect(find.text('Chem Space'), findsOneWidget);
    for (final t in topics) {
      expect(find.text(t.title), findsOneWidget);
    }
    await tester.enterText(find.byType(TextField), 'catalyst');
    await tester.pump();
    expect(find.text('Reaction rate & activation energy'), findsOneWidget);
    expect(find.text('Build an atom'), findsNothing);
  });

  for (final size in const [Size(1400, 900), Size(390, 844)]) {
    for (final topic in topics) {
      testWidgets('${topic.id} works at ${size.width.toInt()}px, with every slider at both ends', (tester) async {
        screen(tester, size);
        await tester.pumpWidget(MaterialApp(home: TopicScreen(topic: topic)));
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 120));
        }
        expect(tester.takeException(), isNull);
        expect(find.text(topic.title), findsOneWidget);

        final sliders = find.byType(ParamSlider, skipOffstage: false);
        for (var i = 0; i < sliders.evaluate().length; i++) {
          for (final low in [true, false]) {
            if (i >= sliders.evaluate().length) break; // e.g. six bonds leave no lone-pair slider
            final s = tester.widget<ParamSlider>(sliders.at(i));
            s.onChanged(low ? s.min : s.max);
            await tester.pump(const Duration(milliseconds: 60));
            await tester.pump(const Duration(milliseconds: 60));
            expect(tester.takeException(), isNull, reason: '${topic.id}: ${s.label} at ${low ? 'min' : 'max'}');
          }
        }
        // Every option chip that belongs to the lab.
        final chips = find.byType(ChoiceChip);
        for (var i = 0; i < chips.evaluate().length; i++) {
          tester.widget<ChoiceChip>(chips.at(i)).onSelected?.call(true);
          await tester.pump(const Duration(milliseconds: 60));
          expect(tester.takeException(), isNull, reason: '${topic.id}: chip $i');
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('the equilibrium lab settles where Q = K', (tester) async {
    screen(tester, const Size(1400, 900));
    await tester.pumpWidget(MaterialApp(home: TopicScreen(topic: topics.firstWhere((t) => t.id == 'equilibrium'))));
    for (var i = 0; i < 300; i++) {
      await tester.pump(const Duration(milliseconds: 50)); // 15 s at 20 frames a second
    }
    final bar = tester.widgetList<ReadoutBar>(find.byType(ReadoutBar, skipOffstage: false)).expand((b) => b.items).toList();
    String value(String label) => bar.firstWhere((r) => r.label == label).value;
    expect(value('Q'), value('K'));
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> tapElement(WidgetTester tester, String symbol) async {
    final box = tester.getRect(find.byType(CanvasBox));
    final (col, row) = elementBySymbol[symbol]!.cell;
    final y = row >= 8 ? row - 0.6 : row - 1.0;
    await tester.tapAt(box.topLeft + Offset(8 + (col - 0.5) * (box.width - 16) / 18, 8 + (y + 0.5) * (box.height - 16) / 9.4));
    await tester.pump();
  }

  testWidgets('periodic table: tapping selects, and both games keep score', (tester) async {
    screen(tester, const Size(1400, 1400));
    await tester.pumpWidget(MaterialApp(home: TopicScreen(topic: topics.firstWhere((t) => t.id == 'periodic'))));
    for (final s in ['H', 'Au', 'U', 'Og']) {
      await tapElement(tester, s);
      expect(find.textContaining('($s)', findRichText: true), findsWidgets, reason: s);
    }
    await tester.tap(find.text('Game: find it'));
    await tester.pump();
    String asked(String before, String after) => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((t) => t.startsWith(before) && t.endsWith(after))
        .replaceFirst(before, '')
        .replaceFirst(after, '');
    final name = asked('Tap ', ' in the table.');
    final target = periodicTable.firstWhere((e) => e.name == name);
    await tapElement(tester, 'U'); // greyed out: ignored
    expect(find.text('Try again'), findsNothing);
    await tapElement(tester, target.symbol == 'Ca' ? 'H' : 'Ca'); // wrong
    expect(find.text('Try again'), findsOneWidget);
    await tapElement(tester, target.symbol);
    expect(find.text('Right'), findsOneWidget);
    expect(find.textContaining('0 / 1', findRichText: true), findsOneWidget); // not at the first try
    final second = asked('Tap ', ' in the table.');
    await tapElement(tester, periodicTable.firstWhere((e) => e.name == second).symbol);
    expect(find.textContaining('1 / 2', findRichText: true), findsOneWidget);

    await tester.tap(find.text('Game: which type?'));
    await tester.pump();
    final q = asked('Which type is ', '?').split(' (').first;
    await tester.tap(find.widgetWithText(ActionChip, periodicTable.firstWhere((e) => e.name == q).type.title));
    await tester.pump();
    expect(find.textContaining('1 / 1', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('periodic table: with accessibility on, a press selects the box that was pressed', (tester) async {
    // The website always runs with accessibility on, and browsers then report clicks as presses on a
    // labelled part of the page. One big pressable drawing meant every click chose its middle.
    screen(tester, const Size(1400, 1400));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(home: TopicScreen(topic: topics.firstWhere((t) => t.id == 'periodic'))));
    final canvas = tester.getRect(find.byType(CanvasBox));
    String shown() => tester
        .widgetList<ReadoutBar>(find.byType(ReadoutBar))
        .expand((b) => b.items)
        .firstWhere((r) => r.label == 'Element')
        .value;
    for (final e in periodicTable) {
      final box = find.bySemanticsLabel('${e.name}, ${e.symbol}, ${e.z}');
      expect(tester.getRect(box).width, lessThan(canvas.width / 17), reason: e.name);
      tester.semantics.tap(find.semantics.byLabel('${e.name}, ${e.symbol}, ${e.z}'));
      await tester.pump();
      expect(shown(), '${e.name} (${e.symbol})');
    }
    // A real tap still works too, and nothing pressable covers the whole drawing.
    await tapElement(tester, 'Mn');
    expect(shown(), 'Manganese (Mn)');
    expect(tester.getSemantics(find.byType(CanvasBox)).getSemanticsData().hasAction(SemanticsAction.tap), isFalse);

    // In the game with hidden symbols, the labels must not give the answer away.
    await tester.tap(find.text('Game: find it'));
    await tester.pump();
    await tester.tap(find.text('Hide the symbols'));
    await tester.pump();
    expect(find.bySemanticsLabel('Sodium, Na, 11'), findsNothing);
    expect(find.bySemanticsLabel('Column 1, row 3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('rates: the percentage shown is the shaded area', (tester) async {
    screen(tester, const Size(1400, 1400));
    await tester.pumpWidget(MaterialApp(home: TopicScreen(topic: topics.firstWhere((t) => t.id == 'rates'))));
    final shown = tester.widgetList<ReadoutBar>(find.byType(ReadoutBar)).expand((b) => b.items).firstWhere((r) => r.label == 'Enough energy to react');
    expect(double.parse(shown.value), closeTo(1.61, 0.01));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('balancing lab: hints solve it, and typed equations work', (tester) async {
    screen(tester, const Size(1400, 1600));
    await tester.pumpWidget(MaterialApp(home: TopicScreen(topic: topics.firstWhere((t) => t.id == 'balancing'))));
    await tester.tap(find.text('Hard'));
    await tester.pump();
    for (var i = 0; i < 4 && find.textContaining('Balanced! Every').evaluate().isEmpty; i++) {
      await tester.tap(find.text('Do one step'));
      await tester.pump();
    }
    expect(find.textContaining('Balanced! Every'), findsOneWidget);
    expect(find.textContaining('0 / 18', findRichText: true), findsOneWidget); // solved with help
    await tester.tap(find.text('Type your own'));
    await tester.pump();
    final field = find.byWidgetPredicate((w) => w is TextField && w.decoration?.labelText == 'Your equation');
    for (final text in ['H2 +', 'fe + O2 -> FeO', 'KMnO4 + HCl -> KCl + MnCl2 + H2O + Cl2']) {
      await tester.enterText(field, text);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: text);
      expect(find.text('Show the answer'), text.startsWith('K') ? findsOneWidget : findsNothing);
    }
    await tester.tap(find.text('Show the answer'));
    await tester.pump();
    expect(find.textContaining('Balanced! Every'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('direct links open a lesson, and Practice opens its questions', (tester) async {
    screen(tester, const Size(1400, 1000));
    final store = PracticeStore(random: math.Random(1));
    addTearDown(store.dispose);
    await tester.pumpWidget(ChemSpaceApp(practice: store));
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pushNamed('/topic/ph');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('KEY FORMULAS'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('practice.open')).last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('practice.check')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('every formula and variable symbol is valid LaTeX', () {
    for (final t in topics) {
      for (final f in [for (final p in reactionPresets) for (final f in p.equation.all) formulaTex(f), ...t.formulas, for (final v in t.variables) symbolToTex(v.symbol)]) {
        expect(Math.tex(f).parseError, isNull, reason: '${t.id}: $f');
      }
      expect(t.assumptions, isNotEmpty, reason: t.id);
      expect(t.tryThis.length, greaterThanOrEqualTo(3), reason: t.id);
    }
    expect(topics.map((t) => t.id).toSet().length, topics.length);
  });

  test('topics are ordered by track, then level', () {
    for (var i = 1; i < topics.length; i++) {
      final a = topics[i - 1], b = topics[i];
      expect(a.track.index < b.track.index || (a.track == b.track && a.level <= b.level), isTrue, reason: b.id);
    }
  });
}
