import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:chem_space/practice/practice_store.dart';

/// Stands in for the browser's localStorage.
class _MemorySaver implements PracticeSaver {
  String? data;

  @override
  String? load() => data;

  @override
  void save(String d) => data = d;

  @override
  void clear() => data = null;
}

void main() {
  group('saved progress', () {
    test('a new visit picks up where the last one stopped', () {
      final saver = _MemorySaver();
      final first = PracticeStore(random: math.Random(1), saver: saver);
      final ohm = first.templatesOf('ph').first;
      final pid = first.templatesOf('gas').first;
      first.record(ohm.id, rightFirstTry: true);
      first.record(ohm.id, rightFirstTry: true);
      first.record(pid.id, rightFirstTry: false);
      expect(saver.data, isNotNull);

      final second = PracticeStore(random: math.Random(1), saver: saver);
      expect(second.statsOf(ohm.id)!.mastered, isTrue);
      expect(second.statsOf(pid.id)!.lastRight, isFalse);
      expect(second.totalTries, 3);
      expect(second.totalFirstTryRight, 2);
      expect(second.mastery('ph'), first.mastery('ph'));
      expect(second.weakTopics(), ['gas']);
      expect(second.toJson(), first.toJson());
    });

    test('Start over leaves nothing saved', () {
      final saver = _MemorySaver();
      final s = PracticeStore(saver: saver);
      s.record(s.templatesOf('ph').first.id, rightFirstTry: true);
      s.reset();
      expect(saver.data, isNull);
      expect(PracticeStore(saver: saver).totalTries, 0);
    });

    test('damaged or old saves start fresh instead of failing', () {
      for (final bad in ['not json', '[]', '{"v":1,"tick":"x","stats":{}}', '{"v":1,"tick":2,"stats":{"ohm.calc":["a"]}}', '{"v":0,"tick":1,"stats":{}}']) {
        final s = PracticeStore(saver: _MemorySaver()..data = bad);
        expect(s.totalTries, 0, reason: bad);
      }
    });

    test('question patterns removed since the save are ignored', () {
      final saver = _MemorySaver()..data = '{"v":1,"tick":4,"stats":{"gone.pattern":[3,2,1,1,4]}}';
      final s = PracticeStore(saver: saver);
      expect(s.statsOf('gone.pattern'), isNull);
      expect(s.totalTries, 0);
    });

    test('without a saver nothing is kept (tests and non-web builds)', () {
      final s = PracticeStore();
      s.record(s.templatesOf('ph').first.id, rightFirstTry: true);
      expect(PracticeStore().totalTries, 0);
    });
  });
}
