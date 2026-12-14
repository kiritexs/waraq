// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Migrate — match preview, run, and summary.
// One screen with four internal phases:
//
//   matching  → search the target source for each novel's title
//   preview   → user reviews/adjusts matches, toggles skips, hits Start
//   running   → migrate each accepted novel in its own transaction
//   done      → summary (migrated / skipped / failed with reasons)
//
// The old novel rows are retained (flipped out of the library) so a bad
// match can be reverted manually — see MigrationService.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/novel_cover.dart';
import '../../browse/data/source_list_notifier.dart' show NovelCardItem;
import '../data/migrate_providers.dart';
import '../data/migration_service.dart';
import '../../downloads/data/download_service.dart';
import '../../../widgets/app_sheet/app_sheets.dart';
import '../../../core/utils/error_messages.dart';

enum _Phase { matching, preview, running, done }

/// A source novel plus its resolved candidate matches on the target.
class _Row {
  _Row(this.novel, this.results)
    : chosen = results.isEmpty ? null : results.first,
      skip = results.isEmpty;

  final NovelEntity novel;
  final List<NovelCardItem> results;
  NovelCardItem? chosen;
  bool skip;

  bool get willMigrate => !skip && chosen != null;
}

class MigrateRunScreen extends ConsumerStatefulWidget {
  const MigrateRunScreen({super.key, required this.request});

  final MigrateRequest request;

  @override
  ConsumerState<MigrateRunScreen> createState() => _MigrateRunScreenState();
}

class _MigrateRunScreenState extends ConsumerState<MigrateRunScreen> {
  _Phase _phase = _Phase.matching;
  final List<_Row> _rows = [];
  int _matched = 0;
  int _total = 0;
  int _ran = 0;
  final List<MigrationOutcome> _outcomes = [];

  @override
  void initState() {
    super.initState();
    _runMatching();
  }

  Future<void> _runMatching() async {
    final req = widget.request;
    final db = ref.read(databaseProvider);
    final novels = await (db.select(
      db.novels,
    )..where((t) => t.id.isIn(req.novelIds))).get();
    // Preserve the selection order the user saw.
    final byId = {for (final n in novels) n.id: n};
    final ordered = [
      for (final id in req.novelIds)
        if (byId[id] != null) byId[id]!,
    ];
    if (!mounted) return;
    setState(() => _total = ordered.length);

    final service = await ref.read(pluginServiceProvider.future);
    for (final novel in ordered) {
      List<NovelCardItem> results;
      try {
        final raw = await service.search(req.targetPluginId, novel.title, 1);
        results = migrationCandidates<NovelCardItem>(
          [
            for (final m in raw)
              (
                url: (m['url'] as String?) ?? '',
                title: (m['title'] as String?) ?? '',
                coverUrl: m['coverUrl'] as String?,
              ),
          ],
          request: req,
          novelUrl: novel.url,
        );
      } catch (_) {
        results = const [];
      }
      if (!mounted) return;
      setState(() {
        _rows.add(_Row(novel, results));
        _matched++;
      });
    }
    if (!mounted) return;
    setState(() => _phase = _Phase.preview);
  }

  Future<void> _startMigration() async {
    // Guard a double-tap: the Start button stays enabled through the first
    // async gap (below), so without this a second tap re-enters and runs
    // every migration twice.
    if (_phase != _Phase.preview) return;
    setState(() {
      _phase = _Phase.running;
      _ran = 0;
      _outcomes.clear();
    });
    final service = await ref.read(migrationServiceProvider.future);
    for (final row in _rows) {
      if (!row.willMigrate) continue;
      final match = row.chosen!;
      final outcome = await service.migrate(
        source: row.novel,
        targetPluginId: widget.request.targetPluginId,
        targetUrl: match.url,
        targetTitle: match.title,
        targetCoverUrl: match.coverUrl,
      );
      // Bring the files across too, once the rows are committed. Done
      // here rather than inside the migration transaction: this is disk
      // I/O, and on Android every write is a SAF round trip.
      final newId = outcome.newNovelId;
      if (outcome.success && newId != null) {
        final downloads = await ref.read(downloadServiceProvider.future);
        await downloads.relocateAfterMigration(
          newNovelId: newId,
          oldNovelUrl: row.novel.url,
        );
      }
      if (!mounted) return;
      setState(() {
        _outcomes.add(outcome);
        _ran++;
      });
    }
    if (!mounted) return;
    setState(() => _phase = _Phase.done);
  }

  Future<void> _pickMatch(_Row row) async {
    final t = AppLocalizations.of(context);
    final chosen = await showAppChoiceSheet<NovelCardItem>(
      context: context,
      title: t.migratePickMatchTitle,
      // Whose match this is: the novel being moved.
      message: row.novel.title,
      selected: row.chosen,
      choices: [
        for (final r in row.results)
          AppSheetChoice(
            value: r,
            label: r.title,
            leading: SizedBox(
              width: 36,
              height: 50,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: NovelCover(
                  coverUrl: r.coverUrl,
                  title: r.title,
                  memCacheWidth: 100,
                ),
              ),
            ),
          ),
      ],
    );
    if (chosen == null || !mounted) return;
    setState(() {
      row.chosen = chosen;
      row.skip = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.browseTabMigrate)),
      body: switch (_phase) {
        _Phase.matching => _ProgressBody(
          label: t.migrateMatchingProgress(_matched, _total),
          value: _total == 0 ? null : _matched / _total,
        ),
        _Phase.preview => _PreviewBody(
          rows: _rows,
          onToggleSkip: (row) => setState(() => row.skip = !row.skip),
          onPick: _pickMatch,
          onStart: _startMigration,
        ),
        _Phase.running => _ProgressBody(
          label: t.migrateRunningProgress(_ran, _plannedCount),
          value: _plannedCount == 0 ? null : _ran / _plannedCount,
        ),
        _Phase.done => _SummaryBody(
          migrated: _outcomes.where((o) => o.success).length,
          failed: _outcomes.where((o) => !o.success).toList(),
          skipped: _total - _outcomes.length,
        ),
      },
    );
  }

  int get _plannedCount => _rows.where((r) => r.willMigrate).length;
}

class _ProgressBody extends StatelessWidget {
  const _ProgressBody({required this.label, required this.value});

  final String label;
  final double? value;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 220, child: LinearProgressIndicator(value: value)),
            const SizedBox(height: AppSpacing.lg),
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _PreviewBody extends StatelessWidget {
  const _PreviewBody({
    required this.rows,
    required this.onToggleSkip,
    required this.onPick,
    required this.onStart,
  });

  final List<_Row> rows;
  final void Function(_Row) onToggleSkip;
  final void Function(_Row) onPick;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final planned = rows.where((r) => r.willMigrate).length;
    return Column(
      children: [
        Expanded(
          child: ContentGutter(
            builder: (context, gutter) => ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final row = rows[i];
                final hasMatch = row.results.isNotEmpty;
                final active = row.willMigrate;
                // A row that will not migrate dims its cover and title only.
                // Its reason ("No match") stays full strength: dimming the
                // whole row took the red reason to ~2.2:1.
                return ListTile(
                  leading: Opacity(
                    opacity: active ? 1 : 0.5,
                    child: SizedBox(
                      width: 40,
                      height: 56,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: NovelCover(
                          coverUrl: row.novel.coverUrl,
                          title: row.novel.title,
                          novelId: row.novel.id,
                          memCacheWidth: 120,
                        ),
                      ),
                    ),
                  ),
                  title: Text(
                    row.novel.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: active
                        ? null
                        : TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  subtitle: Row(
                    children: [
                      // Not colour alone: no match has its own mark.
                      Icon(
                        hasMatch ? Icons.arrow_forward : Icons.error_outline,
                        size: 14,
                        color: hasMatch
                            ? scheme.onSurfaceVariant
                            : scheme.error,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          hasMatch
                              ? (row.chosen?.title ?? t.migrateNoMatch)
                              : t.migrateNoMatch,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: hasMatch
                                    ? scheme.onSurfaceVariant
                                    : scheme.error,
                              ),
                        ),
                      ),
                    ],
                  ),
                  trailing: hasMatch
                      ? Checkbox(
                          value: !row.skip,
                          onChanged: (_) => onToggleSkip(row),
                        )
                      : null,
                  onTap: hasMatch ? () => onPick(row) : null,
                );
              },
            ),
          ),
        ),
        Material(
          color: scheme.surface,
          elevation: 8,
          child: SafeArea(
            top: false,
            child: ContentWidth(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: planned == 0 ? null : onStart,
                    child: Text(t.migrateStartButton(planned)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({
    required this.migrated,
    required this.failed,
    required this.skipped,
  });

  final int migrated;
  final List<MigrationOutcome> failed;
  final int skipped;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: ContentGutter(
            builder: (context, gutter) => ListView(
              padding: EdgeInsets.all(AppSpacing.lg).copyWith(
                left: gutter + AppSpacing.lg,
                right: gutter + AppSpacing.lg,
              ),
              children: [
                Icon(
                  Icons.check_circle_outline,
                  size: 56,
                  color: scheme.primary,
                ),
                const SizedBox(height: AppSpacing.md),
                Center(
                  child: Text(
                    t.migrateSummaryHeading,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Center(
                  child: Text(
                    '${t.migrateSummaryMigrated(migrated)} · '
                    '${t.migrateSummarySkipped(skipped)} · '
                    '${t.migrateSummaryFailed(failed.length)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (failed.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  for (final f in failed)
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.error_outline, color: scheme.error),
                      title: Text(f.title),
                      // By reason, never the exception's own text.
                      subtitle: Text(
                        connectionErrorMessage(context, f.cause) ??
                            (f.failure == MigrationFailure.loadTarget
                                ? t.migrateFailedLoadTarget
                                : t.migrateFailedApply),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: ContentWidth(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => context.go('/browse'),
                  child: Text(t.migrateDone),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
