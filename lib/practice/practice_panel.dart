import 'dart:math' as math;

import 'package:flutter/material.dart' hide Feedback;

import '../data/topics.dart';
import '../l10n/app_language.dart';
import '../l10n/lessons.dart';
import '../widgets/markdown_tex.dart';
import 'formula_calculator.dart';
import 'practice_store.dart';
import 'question.dart';
import 'sketch_view.dart';

IconData kindIcon(PracticeKind k) => switch (k) {
      PracticeKind.graph => Icons.show_chart,
      PracticeKind.calculation => Icons.calculate_outlined,
      PracticeKind.theory => Icons.lightbulb_outline,
    };

String kindLabel(BuildContext context, PracticeKind k) => context.tr('practice.kind.${k.name}');

/// Practice questions, one at a time: answer, get told what's wrong, try again.
/// With [topicId] it practises one lesson; without, it mixes lessons, weak spots first.
class PracticePanel extends StatefulWidget {
  const PracticePanel({super.key, this.topicId, this.topics});
  final String? topicId;

  /// In the mixed mode, only these lessons (null = all).
  final Set<String>? topics;

  @override
  State<PracticePanel> createState() => _PracticePanelState();
}

class _PracticePanelState extends State<PracticePanel> {
  PracticeKind? _kind;
  PracticeTemplate? _template;
  int _seed = 0;

  /// The current question's random seed (tests rebuild the same question with it).
  @visibleForTesting
  int get debugSeed => _seed;
  AppLanguage? _builtIn;
  PracticeQuestion? _question;

  final _input = TextEditingController();
  int? _picked;

  final _wrongPicks = <int>{};
  /// Each check, kept as "how to work out its feedback" rather than the finished text, so the message
  /// follows the language if the student switches it after answering.
  final _feedback = <Feedback Function(PracticeQuestion)>[];
  int _wrongTries = 0;
  bool _solved = false;
  bool _showSolution = false;
  bool _recorded = false;
  String? _inputError;

  // Kept from didChangeDependencies so dispose() can still reach it.
  PracticeStore? _store;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _store = PracticeScope.maybeOf(context);
  }

  @override
  void didUpdateWidget(PracticePanel old) {
    super.didUpdateWidget(old);
    if (old.topicId != widget.topicId || old.topics != widget.topics) _template = null;
  }

  @override
  void dispose() {
    // Leaving after a wrong try still counts as "missed", so it comes back sooner.
    // Saved after this frame: the store can't notify listeners while the tree is being torn down.
    final t = _template, store = _store;
    if (t != null && store != null && !_recorded && _wrongTries > 0) {
      Future.microtask(() => store.record(t.id, rightFirstTry: false));
    }
    _input.dispose();
    super.dispose();
  }

  void _finishIfStarted() {
    final t = _template;
    if (t != null && !_recorded && _wrongTries > 0) {
      _store?.record(t.id, rightFirstTry: false);
      _recorded = true;
    }
  }

  void _newQuestion() {
    _finishIfStarted();
    final store = _store;
    final next = store?.next(topicId: widget.topicId, topics: widget.topics, kind: _kind, avoid: _template?.id);
    setState(() {
      _template = next;
      _seed = math.Random().nextInt(1 << 30);
      _question = null;
      _input.clear();
      _picked = null;
      _wrongPicks.clear();
      _feedback.clear();
      _wrongTries = 0;
      _solved = false;
      _showSolution = false;
      _recorded = false;
      _inputError = null;
    });
  }

  /// Same numbers, current language: the question is remade when the language changes.
  PracticeQuestion? _current(AppLanguage lang) {
    final t = _template;
    if (t == null) return null;
    if (_question == null || _builtIn != lang) {
      _question = t.make(math.Random(_seed));
      _builtIn = lang;
    }
    return _question;
  }

  void _check(PracticeQuestion q) {
    final Feedback Function(PracticeQuestion) check;
    switch (q.answer) {
      case ChoiceAnswer _:
        if (_picked == null) {
          setState(() => _inputError = context.tr('practice.pick'));
          return;
        }
        final pick = _picked!;
        check = (q) => checkChoice(q.answer as ChoiceAnswer, pick);
      case NumberAnswer _:
        final x = parseAnswer(_input.text);
        if (x == null) {
          setState(() => _inputError = context.tr('practice.invalid'));
          return;
        }
        check = (q) => checkNumber(q.answer as NumberAnswer, x);
    }
    final f = check(q);
    if (q.answer is ChoiceAnswer && !f.correct) _wrongPicks.add(_picked!);
    setState(() {
      _inputError = null;
      _feedback.add(check);
      if (f.correct) {
        _solved = true;
        if (!_recorded) {
          _store?.record(_template!.id, rightFirstTry: _wrongTries == 0 && !_showSolution);
          _recorded = true;
        }
      } else {
        _wrongTries++;
        if (_picked != null && q.answer is ChoiceAnswer) _picked = null;
      }
    });
  }

  void _revealSolution() {
    setState(() {
      _showSolution = true;
      if (!_recorded) {
        _store?.record(_template!.id, rightFirstTry: false);
        _recorded = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    if (store == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final lang = context.lang;
    if (_template == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _template == null) _newQuestion();
      });
    }
    final q = _current(lang);
    final kinds = widget.topicId != null ? store.kindsOf(widget.topicId!) : PracticeKind.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.topicId != null) _MasteryLine(topicId: widget.topicId!),
        Wrap(spacing: 6, runSpacing: 6, children: [
          ChoiceChip(
            label: Text(context.tr('practice.all')),
            selected: _kind == null,
            onSelected: (_) {
              _kind = null;
              _newQuestion();
            },
          ),
          for (final k in kinds)
            ChoiceChip(
              key: ValueKey('practice.kind.${k.name}'),
              avatar: Icon(kindIcon(k), size: 16),
              label: Text(kindLabel(context, k)),
              selected: _kind == k,
              onSelected: (_) {
                _kind = k;
                _newQuestion();
              },
            ),
        ]),
        const SizedBox(height: 12),
        if (q == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else ...[
          _questionCard(context, theme, q),
          // The formula the question uses, to work it out without going back to the lesson.
          if (q.formulas.isNotEmpty) ...[
            const SizedBox(height: 12),
            FormulaCalculator(key: ValueKey('practice.calculator.$_seed'), formulas: q.formulas),
          ],
        ],
      ],
    );
  }

  Widget _questionCard(BuildContext context, ThemeData theme, PracticeQuestion q) {
    final t = _template!;
    final topic = topics.where((x) => x.id == t.topicId).firstOrNull;
    final last = _feedback.lastOrNull?.call(q);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        color: theme.colorScheme.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(kindIcon(t.kind), size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
            Text(kindLabel(context, t.kind), style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
            if (widget.topicId == null && topic != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: ActionChip(
                  avatar: Icon(topic.icon, size: 16),
                  label: Text(localizeTopic(topic, context.lang).title, overflow: TextOverflow.ellipsis),
                  tooltip: context.tr('practice.openLesson'),
                  onPressed: () => Navigator.of(context).pushNamed('/topic/${topic.id}'),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ]),
          const SizedBox(height: 8),
          MarkdownTex(q.prompt, key: ValueKey('practice.prompt.$_seed'), style: theme.textTheme.bodyLarge),
          if (q.figure != null) ...[
            const SizedBox(height: 8),
            SketchView(q.figure!, height: 140),
          ],
          const SizedBox(height: 12),
          _answerArea(context, theme, q),
          if (_inputError != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_inputError!, style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (last != null) ...[
            const SizedBox(height: 12),
            _FeedbackBox(feedback: last, tries: _wrongTries),
            if (!last.correct && !last.recognised && q.hint != null && !_showSolution)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _HintBox(q.hint!),
              ),
          ],
          if (_showSolution) ...[
            const SizedBox(height: 12),
            _SolutionBox(q.solution),
          ],
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
            if (!_solved && _wrongTries > 0 && !_showSolution)
              TextButton.icon(
                key: const ValueKey('practice.showSolution'),
                onPressed: _revealSolution,
                icon: const Icon(Icons.visibility_outlined),
                label: Text(context.tr('practice.showSolution')),
              ),
            if (_solved && !_showSolution)
              TextButton.icon(
                onPressed: () => setState(() => _showSolution = true),
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(context.tr('practice.seeWorking')),
              ),
            if (!_solved && !_showSolution)
              FilledButton.icon(
                key: const ValueKey('practice.check'),
                onPressed: () => _check(q),
                icon: const Icon(Icons.check),
                label: Text(context.tr('practice.check')),
              ),
            if (_solved || _showSolution)
              FilledButton.icon(
                key: const ValueKey('practice.next'),
                onPressed: _newQuestion,
                icon: const Icon(Icons.arrow_forward),
                label: Text(context.tr('practice.next')),
              )
            else
              OutlinedButton.icon(
                key: const ValueKey('practice.next'),
                onPressed: _newQuestion,
                icon: const Icon(Icons.skip_next),
                label: Text(context.tr('practice.skip')),
              ),
          ]),
        ],
      ),
    );
  }

  Widget _answerArea(BuildContext context, ThemeData theme, PracticeQuestion q) {
    final locked = _solved || _showSolution;
    switch (q.answer) {
      case NumberAnswer a:
        return TextField(
          key: const ValueKey('practice.input'),
          controller: _input,
          enabled: !locked,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: InputDecoration(
            labelText: context.tr('practice.yourAnswer'),
            suffixText: a.unit.isEmpty ? null : a.unit,
            border: const OutlineInputBorder(),
            helperText: context.tr('practice.inputHelp'),
          ),
          onSubmitted: locked ? null : (_) => _check(q),
          onChanged: (_) {
            if (_inputError != null) setState(() => _inputError = null);
          },
        );
      case ChoiceAnswer a:
        final hasSketches = a.choices.any((c) => c.sketch != null);
        Widget option(int i) {
          final c = a.choices[i];
          final wrong = _wrongPicks.contains(i);
          final right = locked && i == a.correct;
          final selected = _picked == i;
          final color = right
              ? Colors.green.shade600
              : wrong
                  ? theme.colorScheme.error
                  : selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant;
          final letter = String.fromCharCode(65 + i);
          return InkWell(
            key: ValueKey('practice.choice.$i'),
            borderRadius: BorderRadius.circular(12),
            onTap: locked || wrong ? null : () => setState(() => _picked = i),
            // The thicker border eats into the padding by the same amount, so the answer text never shifts,
            // and the colours ease in over 150 ms so the result reads as a change, not a flicker.
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.ease,
              padding: EdgeInsets.all(selected || right || wrong ? 9 : 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color, width: selected || right || wrong ? 2 : 1),
                color: selected
                    ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
                    : theme.colorScheme.primaryContainer.withValues(alpha: 0),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(
                    radius: 11,
                    backgroundColor: color.withValues(alpha: 0.2),
                    child: wrong
                        ? Icon(Icons.close, size: 14, color: color)
                        : right
                            ? Icon(Icons.check, size: 14, color: color)
                            : Text(letter, style: const TextStyle(fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                  if (c.text.isNotEmpty) Expanded(child: MarkdownTex(c.text)),
                ]),
                if (c.sketch != null) ...[
                  const SizedBox(height: 4),
                  SketchView(c.sketch!, height: 110, semanticLabel: '${context.tr('practice.option')} $letter'),
                ],
              ]),
            ),
          );
        }

        if (hasSketches) {
          return LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= 460 ? 2 : 1;
            final w = (box.maxWidth - (cols - 1) * 8) / cols;
            return Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < a.choices.length; i++) SizedBox(width: w, child: option(i)),
            ]);
          });
        }
        return Column(children: [
          for (var i = 0; i < a.choices.length; i++) Padding(padding: const EdgeInsets.only(bottom: 8), child: option(i)),
        ]);
    }
  }
}

class _MasteryLine extends StatelessWidget {
  const _MasteryLine({required this.topicId});
  final String topicId;

  @override
  Widget build(BuildContext context) {
    final store = PracticeScope.maybeOf(context)!;
    final total = store.templatesOf(topicId).length;
    final done = store.masteredIn(topicId);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(
          flex: 2,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: store.mastery(topicId), minHeight: 6),
          ),
        ),
        const SizedBox(width: 10),
        // Long translations wrap instead of pushing past the edge on phones.
        Flexible(
          flex: 3,
          child: Text(context.tr('practice.mastered', {'n': done, 'total': total}), style: theme.textTheme.bodySmall),
        ),
      ]),
    );
  }
}

class _FeedbackBox extends StatelessWidget {
  const _FeedbackBox({required this.feedback, required this.tries});
  final Feedback feedback;
  final int tries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ok = feedback.correct;
    final color = ok ? Colors.green.shade600 : theme.colorScheme.error;
    return Container(
      key: const ValueKey('practice.feedback'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ok ? Icons.check_circle : Icons.error_outline, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MarkdownTex(feedback.message),
            if (!ok)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(context.tr('practice.tryAgain'),
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _HintBox extends StatelessWidget {
  const _HintBox(this.hint);
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.tips_and_updates_outlined, size: 18, color: theme.colorScheme.tertiary),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.tr('practice.hint'), style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.tertiary)),
          MarkdownTex(hint),
        ]),
      ),
    ]);
  }
}

class _SolutionBox extends StatelessWidget {
  const _SolutionBox(this.solution);
  final String solution;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('practice.solution'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('practice.solution'), style: theme.textTheme.labelLarge),
        const SizedBox(height: 4),
        MarkdownTex(solution),
      ]),
    );
  }
}
