// More tab — top-level entry point for Settings / About / etc.
//
// Phase 5c: real `ListView` of menu items, replacing the placeholder.
// Each tile pushes a child route. Sub-pages (Settings, About) live
// outside the More branch but are reachable from here via `context.push`.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.tabMore)),
      body: ListView(
        children: [
          ListTile(
            leading: Icon(Icons.settings_outlined, color: scheme.primary),
            title: Text(t.moreSettings),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/more/settings'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.info_outline, color: scheme.primary),
            title: Text(t.moreAbout),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                t.moreAboutTagline,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            onTap: () {
              // About screen lands in a later 5.x slice. Surface a
              // breadcrumb snackbar instead of a dead tap.
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(t.moreAboutComingSoon)));
            },
          ),
        ],
      ),
    );
  }
}
