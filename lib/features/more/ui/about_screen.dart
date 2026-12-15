// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// About — Phase 5c. Repainted 2026-05-18 with grouped panels.
//
// Top block: brand circle + app name + version chip. No M3 Card —
// just centred typography on the page background.
// Bottom block: AppPanel grouping the License / Source / Copyright
// rows, with the source-code row tappable to copy the URL.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/debug_info.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_info_note.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/app_toast.dart';
import '../../app_update/ui/app_update_section.dart';

/// Source-of-truth for what About shows. Keep in lock-step with
/// pubspec.yaml's `version:` line and the repo `LICENSE` file.
class _AboutFacts {
  static const String version = '0.1.0';
  static const String repoUrl = 'https://github.com/kiritexs/waraq';
}

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.moreAbout)),
      body: ContentGutter(
        builder: (context, gutter) => ListView(
          padding: EdgeInsets.only(
            left: gutter,
            right: gutter,
            bottom: AppSpacing.xl,
          ),
          children: [
            // Identity block — generous whitespace, no card.
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.xxl,
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      AppIcons.book,
                      size: 32,
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(t.appName, style: text.headlineSmall),
                  const SizedBox(height: AppSpacing.xs),
                  _VersionChip(version: _AboutFacts.version),
                ],
              ),
            ),

            if (appUpdateSupported) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppUpdateSection(),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.aboutLicense,
                    subtitle: t.aboutLicenseName,
                    leadingIcon: AppIcons.license,
                  ),
                  AppListRow(
                    title: t.aboutOpenSourceLicenses,
                    subtitle: t.aboutOpenSourceLicensesSubtitle,
                    leadingIcon: AppIcons.info,
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: t.appName,
                      applicationVersion: _AboutFacts.version,
                    ),
                  ),
                  AppListRow(
                    title: t.aboutSourceCode,
                    subtitle: _AboutFacts.repoUrl,
                    leadingIcon: AppIcons.link,
                    trailing: Icon(
                      AppIcons.copy,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () async {
                      await Clipboard.setData(
                        const ClipboardData(text: _AboutFacts.repoUrl),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(
                        context,
                      ).showInfoToast(t.aboutCopiedToClipboard);
                    },
                  ),
                  AppListRow(
                    title: t.aboutDebugInfo,
                    subtitle: t.aboutDebugInfoSubtitle,
                    leadingIcon: Icons.bug_report_outlined,
                    trailing: Icon(
                      AppIcons.copy,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final info = await buildDebugInfo(
                        db: ref.read(databaseProvider),
                        appVersion: _AboutFacts.version,
                      );
                      await Clipboard.setData(ClipboardData(text: info));
                      if (!context.mounted) return;
                      messenger.showInfoToast(t.aboutDebugInfoCopied);
                    },
                  ),
                  AppListRow(
                    title: t.aboutCopyright,
                    subtitle: t.aboutCopyrightHolder,
                    leadingIcon: AppIcons.info,
                  ),
                ],
              ),
            ),
            // Sources are third-party code the user chooses to run; say who
            // stands behind them before anyone has to ask.
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppInfoNote(t.aboutPluginDisclaimer),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small pill chip showing the version — sits under the app name on
/// the identity block.
class _VersionChip extends StatelessWidget {
  const _VersionChip({required this.version});

  final String version;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
      ),
      child: Text(
        'v$version',
        style: text.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
