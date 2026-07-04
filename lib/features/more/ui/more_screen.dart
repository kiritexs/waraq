// More tab — Settings / About / etc.
//
// Refactored 2026-05-18 to use the custom AppPanel + AppListRow
// widgets instead of Material ListTiles — the M3 chrome was the
// thing that read as "default Flutter app".

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tabMore)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          AppPanel(
            children: [
              AppListRow(
                title: t.moreSettings,
                leadingIcon: AppIcons.settings,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/settings'),
              ),
              AppListRow(
                title: t.moreDownloads,
                subtitle: t.moreDownloadsSubtitle,
                leadingIcon: Icons.download_outlined,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/downloads'),
              ),
              AppListRow(
                title: t.moreAbout,
                subtitle: t.moreAboutTagline,
                leadingIcon: AppIcons.about,
                trailing: const _Chevron(),
                onTap: () => context.push('/more/about'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small, muted chevron — far softer than M3's default `chevron_right`.
class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant);
  }
}
