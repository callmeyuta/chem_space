import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../chem/periodic.dart';
import '../l10n/tr.dart';
import '../widgets/controls.dart';
import 'common.dart';

/// One colour per type of element. Used as a tint, so text on top stays readable.
Color typeColor(ElementType t) => switch (t) {
      ElementType.alkali => const Color(0xFFE11D48),
      ElementType.alkalineEarth => const Color(0xFFF97316),
      ElementType.transition => const Color(0xFF3B82F6),
      ElementType.otherMetal => const Color(0xFF64748B),
      ElementType.metalloid => const Color(0xFF14B8A6),
      ElementType.nonmetal => const Color(0xFF22C55E),
      ElementType.halogen => const Color(0xFFFDE047),
      ElementType.noble => const Color(0xFFA855F7),
      ElementType.lanthanide => const Color(0xFFEC4899),
      ElementType.actinide => const Color(0xFFBE185D),
      ElementType.unknown => const Color(0xFF9CA3AF),
    };

enum _Mode {
  types('Types'),
  remember('Remember'),
  find('Game: find it'),
  name('Game: which type?');

  const _Mode(this.title);
  final String title;
}

enum _Pool {
  first20('First 20'),
  tall('Tall columns'),
  all('Whole table');

  const _Pool(this.title);
  final String title;

  bool has(TableElement e) => switch (this) {
        _Pool.first20 => e.z <= 20,
        _Pool.tall => e.outer != null && e.type != ElementType.unknown,
        // The elements nobody knows much about would be unfair questions.
        _Pool.all => e.type != ElementType.unknown,
      };
}

class PeriodicLab extends StatefulWidget {
  const PeriodicLab({super.key, this.random});

  /// For tests: a fixed order of questions.
  final math.Random? random;

  @override
  State<PeriodicLab> createState() => _PeriodicLabState();
}

class _PeriodicLabState extends State<PeriodicLab> {
  late final math.Random _r = widget.random ?? math.Random();
  _Mode mode = _Mode.types;
  int z = 11;
  ElementType? only;
  int trick = 0;
  bool hideWords = false;

  // Games
  _Pool pool = _Pool.first20;
  bool hideSymbols = false;
  int target = 1, tries = 0, right = 0, asked = 0;
  String message = '';
  bool? lastRight;
  bool reveal = false;

  TableElement get sel => periodicTable[z - 1];

  void _setMode(_Mode m) => setState(() {
        mode = m;
        only = null;
        right = asked = 0;
        message = '';
        lastRight = null;
        if (m == _Mode.remember) z = elementBySymbol[memoryTricks[trick].words.first.$1]!.z;
        if (m == _Mode.find || m == _Mode.name) _next();
      });

  void _next() {
    final options = periodicTable.where((e) => pool.has(e) && e.z != target).toList();
    target = options[_r.nextInt(options.length)].z;
    tries = 0;
    reveal = false;
  }

  void _answer(bool ok, String good, String bad) {
    lastRight = ok;
    if (ok) {
      if (tries == 0 && !reveal) right++;
      asked++;
      message = good;
      _next();
    } else {
      tries++;
      if (tries >= 2) reveal = true;
      message = bad;
    }
  }

  void _tap(Offset at, Size size) {
    for (final e in periodicTable) {
      if (_TablePainter.cellOf(e, size).contains(at)) return _pick(e);
    }
  }

  void _pick(TableElement e) {
    setState(() {
      switch (mode) {
        case _Mode.types || _Mode.remember:
          z = e.z;
          only = null; // show this element, not the type picked before
        case _Mode.find:
          if (!pool.has(e)) return; // a greyed-out box is not a guess
          final t = periodicTable[target - 1];
          _answer(
              e.z == target,
              tl('Yes! {0} is {1}, number {2}.', [t.name, t.symbol, t.z]),
              tries >= 1
                  ? tl('That is {0}. {1} is the one with the bright frame. Tap it.', [e.name, t.name])
                  : tl('That is {0}. Hint: {1}', [e.name, _where(t)]));
        case _Mode.name:
          break;
      }
    });
  }

  /// What a screen reader says for one box. Never gives away what is hidden on screen.
  String _boxLabel(TableElement e) {
    final hidden = mode == _Mode.find && hideSymbols ||
        mode == _Mode.remember && hideWords && memoryTricks[trick].words.any((w) => w.$1 == e.symbol);
    if (!hidden) return '${e.name}, ${e.symbol}, ${e.z}';
    final (col, row) = e.cell;
    return tl('Column {0}, row {1}', [col, row]);
  }

  String _where(TableElement t) =>
      t.group == null ? tl('look in the loose rows below.') : tl('look in column {0}, row {1}.', [t.group!, t.period]);

  void _guessType(ElementType g) => setState(() {
        final t = periodicTable[target - 1];
        _answer(
            g == t.type,
            tl('Yes! {0} is one of the {1}.', [t.name, t.type.title.toLowerCase()]),
            tries >= 1
                ? tl('Not quite. It is one of the {0}: {1}. Choose it to go on.', [t.type.title.toLowerCase(), t.type.where.toLowerCase()])
                : tl('Not {0}: those are here: {1}.', [g.title.toLowerCase(), g.where.toLowerCase()]));
      });

  @override
  Widget build(BuildContext context) {
    final c = VizColors.of(context);
    final e = sel;
    final game = mode == _Mode.find || mode == _Mode.name;
    return LabLayout(
      canvas: Stack(children: [
        Builder(
          builder: (ctx) => MouseRegion(
            cursor: mode == _Mode.name ? MouseCursor.defer : SystemMouseCursors.click,
            child: GestureDetector(
              // Without this, the browser reports a quick click as "the whole drawing was pressed",
              // which Flutter turns into a tap on its middle: palladium, whatever was clicked.
              excludeFromSemantics: true,
              onTapUp: (d) => _tap(d.localPosition, (ctx.findRenderObject()! as RenderBox).size),
              child: CanvasBox(aspectRatio: 1.62, painter: _TablePainter(this, c)),
            ),
          ),
        ),
        // Every box is its own button for screen readers (and for the browser's clicks).
        if (mode != _Mode.name)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => Stack(children: [
                for (final x in periodicTable)
                  Positioned.fromRect(
                    rect: _TablePainter.cellOf(x, box.biggest),
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: !game && x.z == z,
                      label: _boxLabel(x),
                      onTap: () => _pick(x),
                      child: const SizedBox.expand(),
                    ),
                  ),
              ]),
            ),
          ),
      ]),
      readouts: game
          ? [
              Readout(tl('Right first time'), '$right / $asked', color: c.good),
            ]
          : [
              Readout(tl('Element'), '${e.name} (${e.symbol})', color: c.primary),
              Readout(tl('Atomic number (protons)'), '${e.z}'),
              Readout(tl('Type'), tl(e.type.title), color: typeColor(e.type)),
              Readout(tl('Column (group)'), e.group == null ? '–' : '${e.group}'),
              Readout(tl('Row (period)'), '${e.period}'),
              Readout(tl('Outer electrons'), e.outer == null ? tl('no simple rule') : '${e.outer}', color: c.accent),
              Readout(tl('At 25 °C'), tl(e.state)),
            ],
      controls: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final m in _Mode.values) ChoiceChip(label: Text(tl(m.title)), selected: m == mode, onSelected: (_) => _setMode(m)),
        ]),
        const SizedBox(height: 10),
        ...switch (mode) {
          _Mode.types => _typesControls(c),
          _Mode.remember => _rememberControls(c),
          _ => _gameControls(c),
        },
      ],
    );
  }

  List<Widget> _typesControls(VizColors c) {
    final t = only ?? sel.type;
    return [
      Text(tl('Tap any element in the table to see its details.'), style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 10),
      Text(tl('Show one type'), style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final x in ElementType.values)
          FilterChip(
            avatar: CircleAvatar(backgroundColor: typeColor(x)),
            showCheckmark: false,
            label: Text(tl(x.title)),
            selected: only == x,
            onSelected: (on) => setState(() {
              only = on ? x : null;
              if (on && sel.type != x) z = periodicTable.firstWhere((e) => e.type == x).z;
            }),
          ),
      ]),
      const SizedBox(height: 10),
      _Note(color: typeColor(t), title: tl(t.title), lines: [
        '${tl('Where')}: ${tl(t.where)}.',
        tl(t.about),
        '${tl('Remember')}: ${tl(t.trick)}',
      ]),
    ];
  }

  List<Widget> _rememberControls(VizColors c) {
    final m = memoryTricks[trick];
    final theme = Theme.of(context);
    return [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (i, x) in memoryTricks.indexed)
          ChoiceChip(label: Text(tl(x.title)), selected: i == trick, onSelected: (_) => setState(() {
                trick = i;
                z = elementBySymbol[x.words.first.$1]!.z;
              })),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (s, w) in m.words)
          Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => z = elementBySymbol[s]!.z),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: typeColor(elementBySymbol[s]!.type).withValues(alpha: sel.symbol == s ? 0.34 : 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: typeColor(elementBySymbol[s]!.type)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text.rich(TextSpan(children: _boldLetters(s, w)), style: theme.textTheme.titleMedium),
                  Text(hideWords ? '?' : '$s · ${elementBySymbol[s]!.name}', style: theme.textTheme.bodySmall),
                ]),
              ),
            ),
          ),
      ]),
      ToggleRow(
          label: tl('Test yourself'),
          subtitle: tl('Hides the symbols, here and in the table.'),
          value: hideWords,
          onChanged: (v) => setState(() => hideWords = v)),
      Padding(padding: const EdgeInsets.only(top: 4), child: Text(tl(m.note), style: theme.textTheme.bodyMedium)),
    ];
  }

  /// "Magpies" for Mg → **M**a**g**pies.
  List<TextSpan> _boldLetters(String symbol, String word) {
    if (hideWords) return [TextSpan(text: word)];
    const bold = TextStyle(fontWeight: FontWeight.w900, decoration: TextDecoration.underline);
    final second = symbol.length > 1 ? word.toLowerCase().indexOf(symbol[1], 1) : -1;
    return [
      for (var i = 0; i < word.length; i++) TextSpan(text: word[i], style: i == 0 || i == second ? bold : null),
    ];
  }

  List<Widget> _gameControls(VizColors c) {
    final t = periodicTable[target - 1];
    return [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final p in _Pool.values)
          ChoiceChip(label: Text(tl(p.title)), selected: p == pool, onSelected: (_) => setState(() {
                pool = p;
                right = asked = 0;
                message = '';
                lastRight = null;
                _next();
              })),
      ]),
      const SizedBox(height: 10),
      Text(mode == _Mode.find ? tl('Tap {0} in the table.', [t.name]) : tl('Which type is {0} ({1})?', [t.name, t.symbol]),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      if (mode == _Mode.find)
        ToggleRow(label: tl('Hide the symbols'), subtitle: tl('Harder: go by position only.'), value: hideSymbols, onChanged: (v) => setState(() => hideSymbols = v))
      else
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final x in ElementType.values)
            if (x != ElementType.unknown && periodicTable.any((e) => pool.has(e) && e.type == x))
              ActionChip(label: Text(tl(x.title)), onPressed: () => _guessType(x)),
        ]),
      if (message.isNotEmpty) ...[
        const SizedBox(height: 10),
        Semantics(liveRegion: true, child: _Note(color: lastRight! ? c.good : c.danger, title: lastRight! ? tl('Right') : tl('Try again'), lines: [message])),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
            onPressed: () => setState(() {
                  message = '';
                  lastRight = null;
                  _next();
                }),
            icon: const Icon(Icons.skip_next_outlined),
            label: Text(tl('Skip'))),
      ),
    ];
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.color, required this.title, required this.lines});
  final Color color;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10), border: Border(left: BorderSide(color: color, width: 4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
        for (final l in lines) Padding(padding: const EdgeInsets.only(top: 4), child: Text(l, style: text.bodyMedium)),
      ]),
    );
  }
}

class _TablePainter extends CustomPainter {
  _TablePainter(this.s, this.c);
  final _PeriodicLabState s;
  final VizColors c;

  static Rect _at(num col, num row, Size size) {
    final w = (size.width - 16) / 18, h = (size.height - 16) / 9.4;
    // The two loose rows sit a little lower.
    final y = row >= 8 ? row - 0.6 : row - 1;
    return Rect.fromLTWH(8 + (col - 1) * w, 8 + y * h, w, h);
  }

  static Rect cellOf(TableElement e, Size size) => _at(e.cell.$1, e.cell.$2, size);

  @override
  void paint(Canvas canvas, Size size) {
    final mode = s.mode;
    final trick = mode == _Mode.remember ? [for (final w in memoryTricks[s.trick].words) w.$1] : null;
    final hideAll = mode == _Mode.find && s.hideSymbols;

    for (final e in periodicTable) {
      final r = cellOf(e, size).deflate(1);
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(4));
      final color = mode == _Mode.name ? c.axis : typeColor(e.type);
      final lit = switch (mode) {
        _Mode.types => s.only == null || e.type == s.only,
        _Mode.remember => trick!.contains(e.symbol),
        _Mode.find => s.pool.has(e),
        _Mode.name => e.z == s.target || (s.reveal && e.type == periodicTable[s.target - 1].type),
      };
      canvas.drawRRect(rr, fillPaint(color.withValues(alpha: lit ? 0.42 : 0.08)));
      final framed = switch (mode) {
        _Mode.types || _Mode.remember => e.z == s.z,
        _Mode.find => s.reveal && e.z == s.target,
        _Mode.name => e.z == s.target,
      };
      if (framed) canvas.drawRRect(rr, strokePaint(c.text, 2.6));

      final ink = lit ? c.text : c.textDim.withValues(alpha: 0.55);
      final hidden = hideAll || (mode == _Mode.remember && s.hideWords && lit);
      final order = trick?.indexOf(e.symbol) ?? -1;
      drawText(canvas, hidden ? '?' : e.symbol, r.center + Offset(0, r.height * 0.1),
          color: ink, size: math.min(r.width * 0.46, r.height * 0.46), weight: FontWeight.w800, anchor: Alignment.center);
      // Small number: place in the sentence while remembering, atomic number otherwise.
      if (r.width > 24 && !hideAll) {
        drawText(canvas, '${order >= 0 ? order + 1 : e.z}', r.topLeft + const Offset(3, 1), color: ink, size: math.min(10, r.height * 0.24));
      }
    }

    for (final (row, t) in const [(6, '57–71'), (7, '89–103')]) {
      final r = _at(3, row, size);
      drawText(canvas, t, r.center, color: c.textDim, size: math.min(10, r.width * 0.25), anchor: Alignment.center);
    }

    // The staircase between metals (left) and nonmetals (right).
    if (mode != _Mode.name) {
      final path = Path();
      for (var i = 0; i < 5; i++) {
        final r = _at(13 + i, 2 + i, size);
        i == 0 ? path.moveTo(r.left, r.top) : path.lineTo(r.left, r.top);
        path.lineTo(r.left, r.bottom);
        path.lineTo(r.right, r.bottom);
      }
      canvas.drawPath(path, strokePaint(c.text, 2.4));
    }

    _middle(canvas, size);
  }

  /// The empty space above the transition metals shows what is selected.
  void _middle(Canvas canvas, Size size) {
    final box = Rect.fromPoints(_at(3, 1, size).topLeft, _at(12, 3, size).bottomRight).deflate(8);
    final big = box.height * 0.5;
    void two(String a, String b, Color color) {
      drawText(canvas, a, Offset(box.center.dx, box.top), color: color, size: big * 0.62, weight: FontWeight.w900, anchor: Alignment.topCenter);
      drawText(canvas, b, Offset(box.center.dx, box.top + big * 1.0), color: c.textDim, size: math.max(10, big * 0.26), anchor: Alignment.topCenter);
    }

    final e = s.sel, t = periodicTable[s.target - 1];
    switch (s.mode) {
      case _Mode.types:
        two(s.only != null ? tl(s.only!.title) : '${e.z}  ${e.name}', s.only != null ? tl(s.only!.where) : tl(e.type.title), c.text);
      case _Mode.remember:
        final hide = s.hideWords && memoryTricks[s.trick].words.any((w) => w.$1 == e.symbol);
        two(hide ? '?' : '${e.z}  ${e.name}', tl(memoryTricks[s.trick].title), c.text);
      case _Mode.find:
        two(tl('Find {0}', [t.name]), tl('Tap it in the table'), c.accent);
      case _Mode.name:
        two('${t.symbol}  ${t.name}', tl('Which type is it?'), c.accent);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
