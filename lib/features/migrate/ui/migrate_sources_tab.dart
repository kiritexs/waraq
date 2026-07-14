// Migrate sub-tab (Browse) — lists installed sources with a badge of how
// many library novels each owns. Sources with zero library novels are
// shown greyed and disabled. Tapping a source opens its migrate list.
// ARCHITECTURE.md §21.2 step 1.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/plugin_icon.dart';
import '../../browse/ui/browse_screen.dart' show installedSourcesProvider;
import '../data/migrate_providers.dart';

class MigrateSourcesTab extends ConsumerWidget {
  const MigrateSourcesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final sourcesAsync = ref.watch(installedSourcesProvider);
    final counts =
        ref.watch(migrateSourceCountsProvider).valueOrNull ?? const {};
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;

    return sourcesAsync.when(
      loading: () => const Center(child: AdaptiveProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text('Failed to read plugins:\n$e'),
        ),
      ),
      data: (sources) {
        final visible = showNsfw
            ? sources
            : sources.where((p) => !p.isNsfw).toList(growable: false);
        // Sources that actually own library novels float to the top;
        // empties sink and grey out but stay visible (§21.2).
        final sorted = [...visible]
          ..sort((a, b) {
            final ca = counts[a.id] ?? 0;
            final cb = counts[b.id] ?? 0;
            if (ca != cb) return cb.compareTo(ca);
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        final anyWithNovels = sorted.any((s) => (counts[s.id] ?? 0) > 0);

        if (sorted.isEmpty) {
          return _CenteredHint(
            icon: Icons.swap_horiz_outlined,
            text: t.migrateEmpty,
          );
        }

        return ListView(
          padding: EdgeInsets.only(
            top: AppSpacing.sm,
            bottom: AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Text(
                anyWithNovels ? t.migrateSelectSource : t.migrateEmpty,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final s in sorted)
              _MigrateSourceRow(source: s, count: counts[s.id] ?? 0),
          ],
        );
      },
    );
  }
}

class _MigrateSourceRow extends StatelessWidget {
  const _MigrateSourceRow({required this.source, required this.count});

  final PluginEntity source;
  final int count;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final enabled = count > 0;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: ListTile(
        enabled: enabled,
        leading: PluginIcon(
          url: source.iconPath,
          pluginId: source.id,
          enabled: enabled,
        ),
        title: Text(source.name),
        subtitle: Text(t.migrateSourceCount(count)),
        trailing: enabled ? const Icon(Icons.chevron_right) : null,
        onTap: enabled
            ? () => context.push('/browse/migrate/source/${source.id}')
            : null,
      ),
    );
  }
}

class _CenteredHint extends StatelessWidget {
  const _CenteredHint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: scheme.outline),
            const SizedBox(height: AppSpacing.lg),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
