// Migrate — source novel selection (ARCHITECTURE.md §21.2 steps 2–3).
//
// Shows the chosen source's library novels with a multi-select list
// (everything selected by default). "Migrate to…" opens a picker of the
// OTHER installed sources; picking one pushes the run screen.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/novel_cover.dart';
import '../../../widgets/plugin_icon.dart';
import '../../browse/ui/browse_screen.dart' show installedSourcesProvider;
import '../data/migrate_providers.dart';
import '../../../widgets/error_state.dart';

class MigrateSourceScreen extends ConsumerStatefulWidget {
  const MigrateSourceScreen({super.key, required this.pluginId});

  final String pluginId;

  @override
  ConsumerState<MigrateSourceScreen> createState() =>
      _MigrateSourceScreenState();
}

class _MigrateSourceScreenState extends ConsumerState<MigrateSourceScreen> {
  // Track DE-selected ids so "everything selected" is the zero-state — no
  // init race waiting for the novel stream to resolve.
  final Set<int> _deselected = {};

  bool _isSelected(int id) => !_deselected.contains(id);

  void _toggle(int id) {
    setState(() {
      if (!_deselected.remove(id)) _deselected.add(id);
    });
  }

  String _sourceName() {
    final sources = ref.read(installedSourcesProvider).valueOrNull ?? const [];
    for (final s in sources) {
      if (s.id == widget.pluginId) return s.name;
    }
    return widget.pluginId;
  }

  Future<void> _pickTargetAndGo(List<int> selectedIds) async {
    final t = AppLocalizations.of(context);
    final showNsfw = ref.read(showNsfwSourcesProvider).valueOrNull ?? false;
    final all = ref.read(installedSourcesProvider).valueOrNull ?? const [];
    final targets = all
        .where((s) => s.id != widget.pluginId && (showNsfw || !s.isNsfw))
        .toList(growable: false);

    final target = await showModalBottomSheet<PluginEntity>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text(
                t.migratePickTargetTitle,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            if (targets.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  t.migrateNoTargets,
                  style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in targets)
                      ListTile(
                        leading: PluginIcon(url: s.iconPath, pluginId: s.id),
                        title: Text(s.name),
                        subtitle: Text('v${s.version}'),
                        onTap: () => Navigator.of(ctx).pop(s),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    if (target == null || !mounted) return;
    context.push(
      '/browse/migrate/run',
      extra: MigrateRequest(
        sourcePluginId: widget.pluginId,
        targetPluginId: target.id,
        novelIds: selectedIds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final novelsAsync = ref.watch(migrateSourceNovelsProvider(widget.pluginId));

    return Scaffold(
      appBar: AppBar(
        title: Text(_sourceName()),
        actions: [
          novelsAsync.maybeWhen(
            data: (novels) {
              final allSelected = _deselected.isEmpty;
              return TextButton(
                onPressed: () => setState(() {
                  _deselected
                    ..clear()
                    ..addAll(allSelected ? novels.map((n) => n.id) : const []);
                }),
                child: Text(
                  allSelected ? t.migrateClearSelection : t.migrateSelectAll,
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: novelsAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ErrorState(
              message: t.migrateLoadNovelsFailed,
              details: e.toString(),
              retryLabel: t.commonRetry,
              onRetry: () =>
                  ref.invalidate(migrateSourceNovelsProvider(widget.pluginId)),
            ),
          ),
        ),
        data: (novels) {
          if (novels.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  t.migrateNoLibraryHere,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          final selectedIds = novels
              .where((n) => _isSelected(n.id))
              .map((n) => n.id)
              .toList(growable: false);
          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  itemCount: novels.length,
                  itemBuilder: (ctx, i) {
                    final n = novels[i];
                    return CheckboxListTile(
                      value: _isSelected(n.id),
                      onChanged: (_) => _toggle(n.id),
                      controlAffinity: ListTileControlAffinity.trailing,
                      secondary: SizedBox(
                        width: 40,
                        height: 56,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: NovelCover(
                            coverUrl: n.coverUrl,
                            title: n.title,
                            novelId: n.id,
                            memCacheWidth: 120,
                          ),
                        ),
                      ),
                      title: Text(
                        n.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
              ),
              _MigrateBar(
                count: selectedIds.length,
                onMigrate: selectedIds.isEmpty
                    ? null
                    : () => _pickTargetAndGo(selectedIds),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MigrateBar extends StatelessWidget {
  const _MigrateBar({required this.count, required this.onMigrate});

  final int count;
  final VoidCallback? onMigrate;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  t.migrateSelectedCount(count),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              FilledButton.icon(
                onPressed: onMigrate,
                icon: const Icon(Icons.swap_horiz),
                label: Text(t.migrateToButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
