import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_language.dart';

import '../visualizers/common.dart';
import '../audio/sound.dart';
import 'tex.dart';

/// A labelled slider for one variable of a formula.
class ParamSlider extends StatelessWidget {
  const ParamSlider({
    super.key,
    required this.symbol,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.unit = '',
    this.decimals = 1,
    this.color,
  });

  final String symbol;
  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final int decimals;
  final Color? color;
  final ValueChanged<double> onChanged;

  /// Rounds to the number of decimals shown, so the lab calculates with exactly the number the
  /// student sees (otherwise "5.0 m/s" could really be 4.97 and a hand check would not match).
  double _snap(double v) {
    final f = math.pow(10, decimals).toDouble();
    return ((v * f).round() / f).clamp(min, max).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 34),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: TexText(symbolToTex(symbol), style: TextStyle(fontSize: 15, color: accent)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis)),
              // Type an exact value instead of sliding to it.
              _ValueField(
                value: value,
                min: min,
                max: max,
                decimals: decimals,
                unit: unit,
                label: '$label, ${texToPlain(symbol)}',
                onChanged: (v) => onChanged(_snap(v)),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(unit, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accent,
              thumbColor: accent,
              overlayColor: accent.withValues(alpha: 0.12),
              trackHeight: 4,
            ),
            // Screen readers announce e.g. "Battery voltage, V: 6.0 V" and the new value while sliding.
            child: MergeSemantics(child: Semantics(
              label: '$label, ${texToPlain(symbol)}',
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: (v) {
                  final s = _snap(v);
                  if (s != value) onChanged(s);
                },
                semanticFormatterCallback: (v) => '${fmt(v, decimals)} $unit'.trim(),
              ),
            )),
          ),
        ],
      ),
    );
  }
}

/// The number at the end of a [ParamSlider]: shows the value, and takes a typed one.
/// A typed value is applied on Enter or when the box loses focus, kept inside the slider's range.
class _ValueField extends StatefulWidget {
  const _ValueField({
    required this.value,
    required this.min,
    required this.max,
    required this.decimals,
    required this.label,
    required this.onChanged,
    this.unit = '',
  });

  final double value, min, max;
  final int decimals;
  final String label, unit;
  final ValueChanged<double> onChanged;

  @override
  State<_ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<_ValueField> {
  late final TextEditingController _text = TextEditingController(text: _shown);
  final FocusNode _focus = FocusNode();

  String get _shown => fmt(widget.value, widget.decimals);

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
      } else {
        _commit();
      }
    });
  }

  @override
  void didUpdateWidget(_ValueField old) {
    super.didUpdateWidget(old);
    // Follow the slider, but never overwrite what the student is typing.
    if (!_focus.hasFocus && _text.text != _shown) _text.text = _shown;
  }

  void _commit() {
    // Accept "2,5" as well as "2.5": several of the app's languages write a decimal comma.
    final typed = double.tryParse(_text.text.trim().replaceAll(',', '.'));
    if (typed != null && typed.isFinite) {
      final v = typed.clamp(widget.min, widget.max).toDouble();
      if (v != widget.value) widget.onChanged(v);
      _text.text = fmt(v, widget.decimals);
      // Say so when the number was changed, so a hand calculation with the typed value isn't silently wrong.
      if (v != typed && mounted) {
        final u = widget.unit.isEmpty ? '' : ' ${widget.unit}';
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(context.tr('slider.clamped', {
              'typed': '${typed == typed.roundToDouble() ? typed.toInt() : typed}$u',
              'min': '${fmt(widget.min, widget.decimals)}$u',
              'max': '${fmt(widget.max, widget.decimals)}$u',
              'value': '${fmt(v, widget.decimals)}$u',
            })),
            duration: const Duration(seconds: 4),
          ));
      }
    } else {
      _text.text = _shown;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chars = math.max(fmt(widget.min, widget.decimals).length, fmt(widget.max, widget.decimals).length);
    return SizedBox(
      width: chars * 9.5 + 26,
      child: Semantics(
        label: context.tr('slider.typeValue', {'name': widget.label}),
        child: TextField(
        controller: _text,
        focusNode: _focus,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        onSubmitted: (_) => _commit(),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
      )),
    );
  }
}

/// One computed result shown under a visualizer.
class Readout {
  const Readout(this.label, this.value, {this.unit = '', this.color});
  final String label;
  final String value;
  final String unit;
  final Color? color;
}

class ReadoutBar extends StatelessWidget {
  const ReadoutBar({super.key, required this.items, this.oneRow = false});
  final List<Readout> items;

  /// All results in a single row (used on phones inside a sideways scroller).
  final bool oneRow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final children = [
        for (final r in items)
          // Read each result as one phrase: "Current: 60 mA".
          MergeSemantics(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: r.color == null ? null : Border(left: BorderSide(color: r.color!, width: 3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(r.label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: r.value,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: r.color,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (r.unit.isNotEmpty) TextSpan(text: ' ${r.unit}', style: theme.textTheme.bodySmall),
                  ]),
                ),
              ],
            ),
          )),
    ];
    if (oneRow) {
      return Row(children: [
        for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), c],
      ]);
    }
    return Wrap(spacing: 8, runSpacing: 8, children: children);
  }
}

/// Rounded canvas box that hosts a [CustomPainter].
class CanvasBox extends StatelessWidget {
  const CanvasBox({super.key, required this.painter, this.aspectRatio = 16 / 10, this.semanticLabel});
  final CustomPainter painter;
  final double aspectRatio;

  /// What the drawing shows, for screen readers. Defaults to the topic's description (see [LabDescription]).
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final label = semanticLabel ?? LabDescription.of(context) ?? context.tr('drawing.fallback');
    return Semantics(
      image: true,
      label: '$label The numbers next to the sliders and in the results describe what the drawing shows.',
      child: ExcludeSemantics(child: _box(context)),
    );
  }

  Widget _box(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: ColoredBox(
          color: VizColors.of(context).background,
          child: CustomPaint(painter: painter, child: const SizedBox.expand()),
        ),
      ),
    );
  }
}

/// Gives every drawing inside a lab a default screen-reader description.
class LabDescription extends InheritedWidget {
  const LabDescription({super.key, required this.description, required super.child});
  final String description;

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LabDescription>()?.description;

  @override
  bool updateShouldNotify(LabDescription oldWidget) => description != oldWidget.description;
}

/// Play / pause / restart buttons for animated labs.
class PlaybackBar extends StatelessWidget {
  const PlaybackBar({super.key, required this.clock});
  final SimClock clock;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ValueListenableBuilder<bool>(
      valueListenable: clock.runningState,
      builder: (context, running, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filledTonal(
            tooltip: running ? context.tr('pause') : context.tr('play'),
            onPressed: clock.toggle,
            // A quick morph between play and pause shows the button heard the press. Never scale from 0.
            icon: AnimatedSwitcher(
              duration: Duration(milliseconds: reduceMotion ? 0 : 150),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(anim), child: child),
              ),
              child: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(running)),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(tooltip: context.tr('restart'), onPressed: clock.reset, icon: const Icon(Icons.replay_rounded)),
        ],
      ),
    );
  }
}

/// Single-choice segmented control.
class ChoiceRow<T> extends StatelessWidget {
  const ChoiceRow({super.key, required this.label, required this.value, required this.options, required this.onChanged});
  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<T>(
              showSelectedIcon: false,
              segments: [
                for (final e in options.entries) ButtonSegment<T>(value: e.key, label: Text(e.value)),
              ],
              selected: {value},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ),
        ],
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  const ToggleRow({super.key, required this.label, required this.value, required this.onChanged, this.subtitle});
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      subtitle: subtitle == null ? null : Text(subtitle!),
      value: value,
      onChanged: onChanged,
    );
  }
}

/// Standard arrangement: canvas, toolbar, live results, then controls.
class LabLayout extends StatelessWidget {
  const LabLayout({super.key, required this.canvas, this.toolbar, this.readouts = const [], this.controls = const [], this.sounds = const []});
  final Widget canvas;

  /// Live sound effects (played only when the student turns sound on).
  final List<SoundSpec> sounds;
  final Widget? toolbar;
  final List<Readout> readouts;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    return sounds.isEmpty ? body : SoundDriver(specs: sounds, child: body);
  }

  Widget _body(BuildContext context) {
    final phone = PhoneTabs.of(context);
    if (phone != null) return _phone(context, phone);
    final wide = WideLabPage.of(context);
    if (wide != null) return _wide(context, wide);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        canvas,
        if (toolbar != null) ...[const SizedBox(height: 8), toolbar!],
        if (readouts.isNotEmpty) ...[const SizedBox(height: 12), ReadoutBar(items: readouts)],
        const SizedBox(height: 8),
        ...controls,
      ],
    );
  }

  /// Wide-screen layout: the drawing and its results stay in view on the left; formulas, sliders and lesson
  /// text scroll on the right. Students no longer scroll between a slider and the picture it changes.
  Widget _wide(BuildContext context, WideLabPage page) {
    return LayoutBuilder(builder: (context, box) {
      // As big as the column allows, but small enough that the results under it still fit on screen.
      final reserve = 40.0 + (toolbar != null ? 56 : 0) + (readouts.isNotEmpty ? 90 : 0);
      final canvasMax = math.max(280.0, box.maxHeight - reserve);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 11,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 10, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: canvasMax),
                    child: Align(heightFactor: 1, child: canvas),
                  ),
                  if (toolbar != null) ...[const SizedBox(height: 8), toolbar!],
                  if (readouts.isNotEmpty) ...[const SizedBox(height: 10), ReadoutBar(items: readouts)],
                ],
              ),
            ),
          ),
          Expanded(
            flex: 9,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 12, 20, 32),
              children: [...page.before, if (controls.isNotEmpty) page.controlsCard(controls), ...page.after],
            ),
          ),
        ],
      );
    });
  }

  /// Phone layout: the drawing and results stay pinned on top; controls and lesson text live in tabs below,
  /// so students can watch the picture while they move a slider instead of scrolling up and down.
  Widget _phone(BuildContext context, PhoneTabs phone) {
    final theme = Theme.of(context);
    final height = MediaQuery.sizeOf(context).height;
    final tabs = [
      PhoneTab(context.tr('tab.controls'), Icons.tune, [...controls]),
      ...phone.tabs,
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Keep the drawing to at most ~42% of the screen so the tabs always have room.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height * 0.42),
                child: Align(heightFactor: 1, child: canvas),
              ),
              if (toolbar != null) ...[const SizedBox(height: 4), toolbar!],
              if (readouts.isNotEmpty) ...[
                const SizedBox(height: 8),
                SingleChildScrollView(scrollDirection: Axis.horizontal, child: ReadoutBar(items: readouts, oneRow: true)),
              ],
            ]),
          ),
          Material(
            color: theme.colorScheme.surface,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [for (final t in tabs) Tab(height: 44, icon: null, child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(t.icon, size: 18), const SizedBox(width: 6), Text(t.label)]))],
            ),
          ),
          Expanded(
            child: TabBarView(children: [
              for (final t in tabs)
                ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 32), children: t.children),
            ]),
          ),
        ],
      ),
    );
  }
}

/// One tab under the drawing on phones.
class PhoneTab {
  const PhoneTab(this.label, this.icon, this.children);
  final String label;
  final IconData icon;
  final List<Widget> children;
}

/// Provided by the topic screen on wide screens: the lesson parts [LabLayout] puts in the right column,
/// around the lab's sliders. The drawing and its results get the left column.
class WideLabPage extends InheritedWidget {
  const WideLabPage({super.key, required this.before, required this.after, required this.controlsCard, required super.child});

  /// Above the controls (topic header, key formulas).
  final List<Widget> before;

  /// Below the controls (experiments, variables, assumptions, code).
  final List<Widget> after;

  /// Wraps the lab's sliders in a card that matches the lesson sections.
  final Widget Function(List<Widget> controls) controlsCard;

  static WideLabPage? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<WideLabPage>();

  @override
  bool updateShouldNotify(WideLabPage oldWidget) => true;
}

/// Provided by the topic screen on narrow screens: the lesson tabs [LabLayout] shows after "Controls".
class PhoneTabs extends InheritedWidget {
  const PhoneTabs({super.key, required this.tabs, required super.child});
  final List<PhoneTab> tabs;

  static PhoneTabs? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PhoneTabs>();

  @override
  bool updateShouldNotify(PhoneTabs oldWidget) => tabs != oldWidget.tabs;
}
