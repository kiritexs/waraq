// Settings index — Phase 5c, repainted 2026-05-18 with custom panels
// + grouped layout so it stops reading as a Material ListView.

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          AppPanel(
            children: [
              AppListRow(
                title: t.settingsAppearance,
                subtitle: t.settingsAppearanceSubtitle,
                leadingIcon: AppIcons.appearance,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/appearance'),
              ),
              AppListRow(
                title: t.settingsReader,
                subtitle: t.settingsReaderSubtitle,
                leadingIcon: AppIcons.book,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/reader'),
              ),
              AppListRow(
                title: t.settingsContent,
                subtitle: t.settingsContentSubtitle,
                leadingIcon: AppIcons.content,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/content'),
              ),
              AppListRow(
                title: t.categoriesTitle,
                subtitle: t.categoriesEmptyBody,
                leadingIcon: Icons.label_outline,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/categories'),
              ),
              AppListRow(
                title: t.settingsNotifications,
                subtitle: t.settingsNotificationsSubtitle,
                leadingIcon: Icons.notifications_outlined,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/notifications'),
              ),
              // Next to Downloads: both answer "where does content come
              // from and go to", and someone hunting for repositories in
              // Settings looks near the source-and-storage rows rather
              // than near theme or security.
              AppListRow(
                title: t.settingsExtensionRepos,
                subtitle: t.settingsExtensionReposSubtitle,
                leadingIcon: Icons.inventory_2_outlined,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/extension-repos'),
              ),
              AppListRow(
                title: t.settingsDownloads,
                subtitle: t.settingsDownloadsSubtitle,
                leadingIcon: Icons.download_outlined,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/downloads'),
              ),
              AppListRow(
                title: t.settingsBackup,
                subtitle: t.settingsBackupSubtitle,
                leadingIcon: Icons.backup_outlined,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/backup'),
              ),
              AppListRow(
                title: t.settingsSecurity,
                subtitle: t.settingsSecuritySubtitle,
                leadingIcon: Icons.lock_outline,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/security'),
              ),
              AppListRow(
                title: t.settingsAdvanced,
                subtitle: t.settingsAdvancedSubtitle,
                leadingIcon: Icons.tune,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings/advanced'),
              ),
            ],
          ),
        ],
      ),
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
