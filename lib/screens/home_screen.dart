import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/topics.dart';
import '../l10n/app_language.dart';
import '../l10n/lessons.dart';
import '../models/topic.dart';
import '../practice/practice_screen.dart';
import '../widgets/logo.dart';
import '../widgets/settings_button.dart';
import '../widgets/tex.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String query = '';
  int? level;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final hPad = math.max(16.0, (width - 1200) / 2);
    final lang = context.lang;
    // Cards show each topic in the reader's language; search finds it in that language or in English.
    final results = [
      for (final t in topics)
        if ((level == null || t.level == level) && (t.matches(query) || localizeTopic(t, lang).matches(query))) localizeTopic(t, lang),
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(hPad, MediaQuery.paddingOf(context).top + 28, hPad, 24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [theme.colorScheme.primaryContainer, theme.colorScheme.surface],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const ChemSpaceLogo(size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Chem Space', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
                    ),
                    const PracticeButton(),
                    const SettingsButton(),
                  ]),
                  const SizedBox(height: 6),
                  Text(
                    context.tr('home.tagline'),
                    style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: SearchBar(
                      hintText: context.tr('home.searchHint'),
                      leading: const Icon(Icons.search),
                      elevation: const WidgetStatePropertyAll(0),
                      onChanged: (v) => setState(() => query = v),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(context.tr('home.allLevels')),
                        selected: level == null,
                        onSelected: (_) => setState(() => level = null),
                      ),
                      for (var i = 1; i <= levelNames.length; i++)
                        ChoiceChip(
                          label: Row(mainAxisSize: MainAxisSize.min, children: [
                            _LevelDots(level: i, size: 6),
                            const SizedBox(width: 8),
                            // With the number of lessons, so a short list (e.g. 2) is expected, not a surprise.
                            Flexible(
                              child: Text('${context.tr('level.$i')} (${topics.where((t) => t.level == i).length})',
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ]),
                          selected: level == i,
                          onSelected: (sel) => setState(() => level = sel ? i : null),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (results.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    query.isEmpty ? context.tr('home.noTopicsAtLevel') : context.tr('home.noMatch', {'query': query}),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
            ),
          for (final track in Track.values)
            ...() {
              final list = results.where((t) => t.track == track).toList();
              if (list.isEmpty) return <Widget>[];
              return [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 10),
                  sliver: SliverToBoxAdapter(
                    child: Row(children: [
                      Icon(track.icon, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(context.tr('track.${track.name}.title'),
                              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                          Text(context.tr('track.${track.name}.subtitle'),
                              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                        ]),
                      ),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 400,
                      mainAxisExtent: 196,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      // Step numbers only make sense on the full path; with a filter they would jump (1, 2, 12…).
                      (context, i) => _TopicCard(
                          topic: list[i],
                          step: level == null && query.trim().isEmpty ? topics.indexWhere((t) => t.id == list[i].id) + 1 : null),
                      childCount: list.length,
                    ),
                  ),
                ),
              ];
            }(),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}

/// Four dots: how many are filled shows the education level.
class _LevelDots extends StatelessWidget {
  const _LevelDots({required this.level, this.size = 7});
  final int level;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 4; i++)
          Container(
            width: size,
            height: size,
            margin: EdgeInsets.only(left: i == 1 ? 0 : size * 0.4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= level ? scheme.primary : scheme.outlineVariant,
            ),
          ),
      ],
    );
  }
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.topic, required this.step});
  final Topic topic;

  /// Position on the learning path, or null when the list is filtered.
  final int? step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => Navigator.of(context).pushNamed('/topic/${topic.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(topic.icon, color: theme.colorScheme.onPrimaryContainer, size: 22),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                      step == null
                          ? context.tr('level.${topic.level}')
                          : '${context.tr('home.step', {'n': step!})} · ${context.tr('level.${topic.level}')}',
                      overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium),
                ),
                const SizedBox(width: 6),
                _LevelDots(level: topic.level),
              ]),
              const SizedBox(height: 10),
              Text(topic.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              SizedBox(
                height: 30,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: TexText(topic.formulas.first, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.primary)),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(topic.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ),
              if (topic.code != null)
                Row(children: [
                  Icon(Icons.code, size: 14, color: theme.colorScheme.tertiary),
                  const SizedBox(width: 4),
                  Text(context.tr('home.includesCode', {'language': topic.code!.language}),
                      style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.tertiary)),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
