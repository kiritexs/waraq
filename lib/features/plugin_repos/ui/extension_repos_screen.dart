// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Extension repositories, on their own screen.
//
// WHY IT LEFT BROWSE
// ------------------
// Repositories used to sit inline on Browse › Extensions, above the
// extension lists. That put a setup step — something you touch once,
// when you first install the app, and then maybe twice a year — at the
// top of a screen you open to find and update extensions. It pushed the
// two things you actually came for below the fold, and it made a list of
// URLs the first thing the tab said about itself.
//
// The tab now reaches it through a single icon in the app bar, which is
// the right weight for a rarely-used destination, and Settings carries a
// row for people who look for configuration where configuration lives.
// Both land here.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/content_width.dart';
import 'plugin_repos_section.dart';

class ExtensionReposScreen extends ConsumerWidget {
  const ExtensionReposScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(t.pluginReposSectionTitle)),
      body: ContentGutter(
        maxWidth: ContentWidths.settings,
        builder: (context, gutter) => ListView(
          padding: (EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          )).add(EdgeInsets.symmetric(horizontal: gutter)),
          children: [const PluginReposSection()],
        ),
      ),
    );
  }
}
