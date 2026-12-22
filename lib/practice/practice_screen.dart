import 'package:flutter/material.dart';

import '../data/topics.dart';
import '../l10n/app_language.dart';
import '../l10n/lessons.dart';
import '../models/topic.dart';
import '../widgets/settings_button.dart';
import 'practice_panel.dart';
import 'practice_store.dart';

/// Opens the practice page, on the module [topicId] if given, otherwise on the mix of every module.
void openPractice(BuildContext context, {String? topicId}) => Navigator.of(context).push(MaterialPageRoute(
      settings: const RouteSettings(name: '/practice'),
      builder: (_) => PracticeScreen(initialTopic: topicId),
    ));

/// The "Practice" button that sits beside the gear in the top-right corner.
/// On a lesson page it opens that lesson's questions.
class PracticeButton extends StatelessWidget {
  const PracticeButton({super.key, this.topicId});

  final String? topicId;

  @override
  Widget build(BuildContext context) {
    final label = context.tr('practice.title');
    // Phones: just the icon, so the title keeps its room.
    if (MediaQuery.sizeOf(context).width < 600) {
      return IconButton(
        key: const ValueKey('practice.open'),
        tooltip: label,
        icon: const Icon(Icons.quiz_outlined),
        onPressed: () => openPractice(context, topicId: topicId),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilledButton.tonalIcon(
        key: const ValueKey('practice.open'),
        onPressed: () => openPractice(context, topicId: topicId),
        icon: const Icon(Icons.quiz_outlined, size: 18),
        label: Text(label),
      ),
    );
  }
}

/// Practice page: choose any module (or a mix of all of them) and answer its questions.
/// Progress is saved in this browser only; "Start over" clears it, so nothing need stay behind on a shared computer.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, this.initialTopic});

  final String? initialTopic;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  /// The module being practised (null = every module, weak spots first).
  late String? _topic = widget.initialTopic;

  void _choose(String? id) => setState(() => _topic = id);

  Future<void> _reset(PracticeStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(context.tr('practice.resetConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.tr('practice.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.tr('practice.reset'))),
        ],
      ),
    );
    if (ok == true) store.reset();
  }

  @override
  Widget build(BuildContext context) {
    final store = PracticeScope.maybeOf(context)!;
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final current = _topic == null ? null : topics.where((t) => t.id == _topic).firstOrNull;
    final currentTitle = current == null ? context.tr('practice.mix') : localizeTopic(current, context.lang).title;

    final content = ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        if (!wide) ...[
          // Phones and tablets: the module list opens from this button.
          OutlinedButton.icon(
            key: const ValueKey('practice.chooseModule'),
            style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft, padding: const EdgeInsets.all(14)),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (sheet) => DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.8,
                maxChildSize: 0.95,
                builder: (_, controller) => _ModuleList(
                  selected: _topic,
                  controller: controller,
                  onSelected: (id) {
                    Navigator.pop(sheet);
                    _choose(id);
                  },
                ),
              ),
            ),
            icon: const Icon(Icons.menu_book_outlined),
            label: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('practice.chooseModule'), style: theme.textTheme.labelSmall),
                  Text(currentTitle, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                ]),
              ),
              const Icon(Icons.expand_more),
            ]),
          ),
          const SizedBox(height: 12),
        ] else ...[
          Text(currentTitle, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
        ],
        Text(
          context.tr(_topic == null ? 'practice.forYouHint' : 'practice.hintLine'),
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Icon(Icons.info_outline, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              context.tr('practice.sessionNote'),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ]),
        // The visit's overall score only on the mix page: on one module it would count other modules' answers
        // (that module's own progress is shown in the panel's mastery line).
        if (_topic == null && store.totalTries > 0) ...[
          const SizedBox(height: 8),
          Text(
            context.tr('practice.stats', {'right': store.totalFirstTryRight, 'tried': store.totalTries}),
            style: theme.textTheme.titleSmall,
          ),
        ],
        const SizedBox(height: 16),
        PracticePanel(
          key: ValueKey('practice.${_topic ?? 'mix'}'),
          topicId: _topic,
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('practice.title')),
        actions: [
          IconButton(
            key: const ValueKey('practice.reset'),
            tooltip: context.tr('practice.reset'),
            icon: const Icon(Icons.restart_alt),
            onPressed: () => _reset(store),
          ),
          const SettingsButton(),
          const SizedBox(width: 4),
        ],
      ),
      body: wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 320, child: _ModuleList(selected: _topic, onSelected: _choose)),
              const VerticalDivider(width: 1),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: content),
                ),
              ),
            ])
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: content),
            ),
    );
  }
}

/// Every module that has practice questions, by track, with how well each is known.
class _ModuleList extends StatelessWidget {
  const _ModuleList({required this.selected, required this.onSelected, this.controller});

  final String? selected;
  final ValueChanged<String?> onSelected;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final store = PracticeScope.maybeOf(context)!;
    final theme = Theme.of(context);
    final weak = store.weakTopics().toSet();

    Widget tile(String? id, String title, {Widget? leading, int? level}) {
      final tried = id != null && store.triedTopic(id);
      return ListTile(
        key: ValueKey('practice.module.${id ?? 'mix'}'),
        dense: true,
        selected: selected == id,
        selectedTileColor: theme.colorScheme.secondaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: leading,
        title: Text(title),
        // The level, so a student can pick modules for their year.
        subtitle: level == null ? null : Text(context.tr('level.$level'), style: theme.textTheme.labelSmall),
        trailing: id == null
            ? null
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (weak.contains(id))
                  Tooltip(
                    message: context.tr('practice.weakSpots'),
                    child: Icon(Icons.priority_high, size: 16, color: theme.colorScheme.error),
                  ),
                if (tried) Text('${(store.mastery(id) * 100).round()}%', style: theme.textTheme.labelSmall),
              ]),
        onTap: () => onSelected(id),
      );
    }

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      children: [
        tile(null, context.tr('practice.mix'), leading: const Icon(Icons.shuffle)),
        for (final track in Track.values)
          ...() {
            final list = [
              for (final t in topics)
                if (t.track == track && store.templatesOf(t.id).isNotEmpty) t
            ];
            if (list.isEmpty) return <Widget>[];
            return [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
                child: Row(children: [
                  Icon(track.icon, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      context.tr('track.${track.name}.title'),
                      style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w800),
                    ),
                  ),
                ]),
              ),
              for (final t in list) tile(t.id, localizeTopic(t, context.lang).title, level: t.level),
            ];
          }(),
      ],
    );
  }
}
