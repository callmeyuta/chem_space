import 'package:flutter/material.dart';

import '../audio/sound.dart';
import '../l10n/app_language.dart';

/// Gear button for the top-right corner. Opens one menu with the lab sound
/// switch and the language list, so both live in the same place on every page.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final languages = LanguageScope.controllerOf(context);
    final current = context.lang;

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Text(
            text,
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w800),
          ),
        );

    return MenuAnchor(
      menuChildren: [
        heading(context.tr('sound')),
        if (soundSupported)
          ValueListenableBuilder<bool>(
            valueListenable: soundOn,
            builder: (context, on, _) => CheckboxMenuButton(
              value: on,
              closeOnActivate: false,
              onChanged: (_) => toggleSound(),
              child: Text(context.tr('sound.labEffects')),
            ),
          )
        else
          MenuItemButton(
            leadingIcon: const Icon(Icons.volume_off),
            onPressed: null,
            child: Text(context.tr('sound.unsupported')),
          ),
        if (AppLanguage.available.length > 1) ...[
        const Divider(height: 12),
        heading(context.tr('language')),
        // Each language is written in its own script, so readers find theirs
        // whatever language is showing now.
        for (final l in AppLanguage.available)
          RadioMenuButton<AppLanguage>(
            value: l,
            groupValue: current,
            onChanged: (v) {
              if (v != null) languages?.select(v);
            },
            child: Text(l.nativeName),
          ),
        ],
        const SizedBox(height: 6),
      ],
      // The tooltip alone is not always read out on the web, so the icon carries
      // the name and the tooltip is only for sighted mouse users.
      builder: (context, menu, _) => Tooltip(
        message: context.tr('settings'),
        excludeFromSemantics: true,
        child: IconButton(
          icon: Icon(Icons.settings, semanticLabel: context.tr('settings')),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    );
  }
}
