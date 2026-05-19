// About — Phase 5c.
//
// Standalone screen reachable from More → About. Shows the app
// identity (name + version + license + repo URL) without external
// package_info_plus dep — version is hardcoded to match pubspec.yaml.
// When v0.1 cuts and a build pipeline lands, swap this for the real
// package metadata.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Source-of-truth for what About shows. Keep in lock-step with
/// pubspec.yaml's `version:` line and the repo `LICENSE` file.
class _AboutFacts {
  static const String version = '0.1.0';
  static const String license = 'Waraq Source-Available License';
  static const String repoUrl = 'https://github.com/kiritexs/novel';
  static const String copyright = '© 2026 Novel Reader contributors';
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.moreAbout)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          // App identity block — large brand badge + version chip.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: AppSpacing.lg,
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    Icons.menu_book_outlined,
                    size: 36,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(t.appName, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'v${_AboutFacts.version}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Detail rows. Tapping the repo URL copies it (no
          // url_launcher dep yet — defer to a later UX pass).
          ListTile(
            leading: Icon(Icons.copyright_outlined, color: scheme.primary),
            title: Text(t.aboutLicense),
            subtitle: const Text(_AboutFacts.license),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.link_outlined, color: scheme.primary),
            title: Text(t.aboutSourceCode),
            subtitle: const Text(_AboutFacts.repoUrl),
            trailing: const Icon(Icons.copy_outlined),
            onTap: () async {
              await Clipboard.setData(
                const ClipboardData(text: _AboutFacts.repoUrl),
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(t.aboutCopiedToClipboard)));
            },
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.info_outline, color: scheme.primary),
            title: Text(t.aboutCopyright),
            subtitle: const Text(_AboutFacts.copyright),
          ),
        ],
      ),
    );
  }
}
