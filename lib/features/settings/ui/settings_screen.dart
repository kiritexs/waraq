// Settings index — Phase 5c.
//
// Top-level Settings landing reachable from More → Settings. Each row
// pushes a category sub-screen. Categories grow as later 5.x slices
// land (Content/NSFW, Reader, Developer, etc.).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/generated/app_localizations.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ListView(
        children: [
          ListTile(
            leading: Icon(Icons.palette_outlined, color: scheme.primary),
            title: Text(t.settingsAppearance),
            subtitle: Text(t.settingsAppearanceSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/more/settings/appearance'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.tune_outlined, color: scheme.primary),
            title: Text(t.settingsContent),
            subtitle: Text(t.settingsContentSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/more/settings/content'),
          ),
        ],
      ),
    );
  }
}
