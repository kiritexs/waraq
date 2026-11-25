// Migrate sub-tab (Browse) — lists installed sources with a badge of how
// many library novels each owns. Sources with zero library novels are
// shown greyed and disabled. Tapping a source opens its migrate list.
// ARCHITECTURE.md §21.2 step 1.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/plugin_icon.dart';
import '../../../widgets/source_health_badge.dart';
import '../../browse/ui/browse_screen.dart' show installedSourcesProvider;
import '../data/migrate_providers.dart';
import '../../../widgets/error_state.dart';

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
    final failing =
        ref.watch(failingSourcesProvider).valueOrNull ??
        const <String, DateTime>{};

    return sourcesAsync.when(
      loading: () => const Center(child: AdaptiveProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ErrorState(
            message: t.migrateLoadSourcesFailed,
            details: e.toString(),
            retryLabel: t.commonRetry,
            onRetry: () => ref.invalidate(installedSourcesProvider),
          ),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Say what migrating DOES before asking the user to
                  // pick. "Migrate" is the one tab here whose name
                  // doesn't explain itself, and the fear it raises —
                  // "will I lose my progress?" — is precisely what
                  // stops people using it.
                  Text(
                    t.migrateLeadIn,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                  if (!anyWithNovels) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      t.migrateEmpty,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (anyWithNovels)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  t.migrateSourcesInLibrary,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            for (final s in sorted)
              _MigrateSourceRow(
                source: s,
                count: counts[s.id] ?? 0,
                notResponding: failing.containsKey(s.id),
              ),
          ],
        );
      },
    );
  }
}

class _MigrateSourceRow extends StatelessWidget {
  const _MigrateSourceRow({
    required this.source,
    required this.count,
    this.notResponding = false,
  });

  final PluginEntity source;
  final int count;

  /// Every one of this source's library novels failed the last refresh.
  /// Flagged here rather than after the tap, because migrating FROM a
  /// dead source is fine — migrating TO one is the mistake, and the
  /// user can only avoid it if the label is on the list.
  final bool notResponding;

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
        subtitle: Row(
          children: [
            Flexible(
              child: Text(
                t.migrateSourceCount(count),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (notResponding) ...[
              const SizedBox(width: AppSpacing.sm),
              const SourceHealthBadge(),
            ],
          ],
        ),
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
            Icon(
              icon,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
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
