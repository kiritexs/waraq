// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings — the list of categories, and on a wide window the open
// category beside it (UI/UX batch 2, decision 1; Android's own Settings
// on large screens).
//
// Every settings route renders this screen with its section (the routes
// are for deep links — Browse opens Extension repositories directly):
//   - narrow: the list, or one page with the usual back arrow;
//   - wide (≥ 840 × 480): the list (320 dp) and the page side by side;
//     the page carries no back arrow of its own — the list's bar is the
//     way out.
// Picking a category NEVER pushes a route, narrow or wide: it opens in
// place, and Back from a page picked in place returns to the list. A
// pushed route per pick stacked a second Settings under the first as
// soon as the window turned wide, and leaving took two backs. The open
// page also survives the window changing width either way.

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../backup/ui/settings_backup_screen.dart';
import '../../downloads/ui/settings_downloads_screen.dart';
import '../../library/ui/settings_categories_screen.dart';
import '../../plugin_repos/ui/extension_repos_screen.dart';
import 'settings_advanced_screen.dart';
import 'settings_appearance_screen.dart';
import 'settings_content_screen.dart';
import 'settings_notifications_screen.dart';
import 'settings_reader_screen.dart';
import 'settings_security_screen.dart';

/// One settings category: its route segment, how the list shows it, and
/// its page.
class SettingsSection {
  const SettingsSection({
    required this.id,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.page,
  });

  final String id;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget Function() page;
}

/// The categories, in list order. Their ids are the routes under
/// `/more/settings/`.
List<SettingsSection> settingsSections(AppLocalizations t) => [
  SettingsSection(
    id: 'appearance',
    icon: AppIcons.appearance,
    title: t.settingsAppearance,
    subtitle: t.settingsAppearanceSubtitle,
    page: () => const SettingsAppearanceScreen(),
  ),
  SettingsSection(
    id: 'reader',
    icon: AppIcons.book,
    title: t.settingsReader,
    subtitle: t.settingsReaderSubtitle,
    page: () => const SettingsReaderScreen(),
  ),
  SettingsSection(
    id: 'content',
    icon: AppIcons.content,
    title: t.settingsContent,
    subtitle: t.settingsContentSubtitle,
    page: () => const SettingsContentScreen(),
  ),
  SettingsSection(
    id: 'categories',
    icon: Icons.label_outline,
    title: t.categoriesTitle,
    subtitle: t.categoriesEmptyBody,
    page: () => const SettingsCategoriesScreen(),
  ),
  SettingsSection(
    id: 'notifications',
    icon: Icons.notifications_outlined,
    title: t.settingsNotifications,
    subtitle: t.settingsNotificationsSubtitle,
    page: () => const SettingsNotificationsScreen(),
  ),
  SettingsSection(
    id: 'extension-repos',
    icon: Icons.inventory_2_outlined,
    title: t.settingsExtensionRepos,
    subtitle: t.settingsExtensionReposSubtitle,
    page: () => const ExtensionReposScreen(),
  ),
  SettingsSection(
    id: 'downloads',
    icon: Icons.download_outlined,
    title: t.settingsDownloads,
    subtitle: t.settingsDownloadsSubtitle,
    page: () => const SettingsDownloadsScreen(),
  ),
  SettingsSection(
    id: 'backup',
    icon: Icons.backup_outlined,
    title: t.settingsBackup,
    subtitle: t.settingsBackupSubtitle,
    page: () => const SettingsBackupScreen(),
  ),
  SettingsSection(
    id: 'security',
    icon: Icons.lock_outline,
    title: t.settingsSecurity,
    subtitle: t.settingsSecuritySubtitle,
    page: () => const SettingsSecurityScreen(),
  ),
  SettingsSection(
    id: 'advanced',
    icon: Icons.tune,
    title: t.settingsAdvanced,
    subtitle: t.settingsAdvancedSubtitle,
    page: () => const SettingsAdvancedScreen(),
  ),
];

/// Width of the category list beside an open page.
const double _kListPaneWidth = 320;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.section});

  /// The category this route opens (`/more/settings/<id>`); null for the
  /// list itself.
  final String? section;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// The open category — the route's, or the one picked beside the list.
  late String? _selected = widget.section;

  /// A category was picked here (not opened by route): its page shows in
  /// place, and Back returns to the list rather than leaving Settings.
  bool _pickedInPlace = false;

  void _pick(SettingsSection s) => setState(() {
    _selected = s.id;
    _pickedInPlace = true;
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final sections = settingsSections(t);
    SettingsSection? find(String? id) {
      for (final s in sections) {
        if (s.id == id) return s;
      }
      return null;
    }

    if (isTwoPane(context)) {
      final open = find(_selected) ?? sections.first;
      return Material(
        child: Row(
          children: [
            SizedBox(
              width: _kListPaneWidth,
              child: _SectionList(
                sections: sections,
                selectedId: open.id,
                onPick: _pick,
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(child: _PagePane(section: open)),
          ],
        ),
      );
    }

    final open = find(_selected);
    if (open != null && (widget.section != null || _pickedInPlace)) {
      // A page its route opened pops as usual; a page picked here returns
      // to the list.
      return PopScope(
        canPop: !_pickedInPlace,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            setState(() {
              _selected = null;
              _pickedInPlace = false;
            });
          }
        },
        child: open.page(),
      );
    }
    return _SectionList(sections: sections, onPick: _pick);
  }
}

/// The categories, as a page of their own (narrow) or the list pane.
class _SectionList extends StatelessWidget {
  const _SectionList({
    required this.sections,
    required this.onPick,
    this.selectedId,
  });

  final List<SettingsSection> sections;
  final ValueChanged<SettingsSection> onPick;

  /// The category open beside the list; null when the list is the page.
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final beside = selectedId != null;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ContentGutter(
        maxWidth: ContentWidths.settings,
        builder: (context, gutter) => ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg + gutter,
            AppSpacing.sm,
            AppSpacing.lg + gutter,
            AppSpacing.xl,
          ),
          children: [
            AppPanel(
              children: [
                for (final s in sections)
                  AppListRow(
                    title: s.title,
                    // Beside the page the list is narrow; the page
                    // itself says what the category holds.
                    subtitle: beside ? null : s.subtitle,
                    leadingIcon: s.icon,
                    selected: s.id == selectedId,
                    trailing: beside ? null : const _Chevron(),
                    onTap: () => onPick(s),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The open category's page, beside the list. In its own one-page
/// navigator, so its app bar shows no back arrow (nothing to pop there)
/// and swapping categories replaces it instead of stacking history.
class _PagePane extends StatelessWidget {
  const _PagePane({required this.section});

  final SettingsSection section;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: ValueKey('settings-pane-${section.id}'),
      pages: [
        MaterialPage<void>(key: ValueKey(section.id), child: section.page()),
      ],
      onDidRemovePage: (_) {},
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant);
  }
}
