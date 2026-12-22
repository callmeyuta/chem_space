import 'dart:math' as math;

import 'package:chem_space/data/topics.dart';
import 'package:chem_space/main.dart';
import 'package:chem_space/practice/practice_store.dart';
import 'package:chem_space/screens/topic_screen.dart';
import 'package:chem_space/visualizers/reaction_labs.dart';
import 'package:chem_space/widgets/controls.dart';
import 'package:chem_space/widgets/tex.dart';
import 'package:flutter/material.dart';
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
      for (final f in [for (final r in Reaction.values) for (final s in r.all) formulaTex(s.formula), ...t.formulas, for (final v in t.variables) symbolToTex(v.symbol)]) {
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
