// Settings → Content — Phase 5c.
//
// Currently hosts a single toggle: "Show NSFW sources". When OFF
// (default), Browse → Sources and the Available section in
// Extensions both hide rows whose `isNsfw == true` (per
// ARCHITECTURE.md §15.3). Library novels added while the toggle was
// ON remain visible — we don't apply the filter to user data, only to
// source discovery.
//
// Later 5.x slices will add more content settings here (default
// content language, age-gate confirmation flow, blocked-source list).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../l10n/generated/app_localizations.dart';

class SettingsContentScreen extends ConsumerWidget {
  const SettingsContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsContent)),
      body: ListView(
        children: [
          SwitchListTile(
            value: showNsfw,
            onChanged: (next) {
              ref.read(appSettingsServiceProvider).setShowNsfwSources(next);
            },
            title: Text(t.settingsShowNsfwSources),
            subtitle: Text(t.settingsShowNsfwSourcesSubtitle),
            secondary: Icon(
              Icons.no_adult_content_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}
