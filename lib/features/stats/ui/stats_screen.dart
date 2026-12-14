// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Statistics — what you have read, and what is taking up space.
//
// Figures are grouped by the question they answer (Library / Reading /
// Storage) rather than listed flat, because a flat list of eight numbers
// reads as a dump. Each row is label-left, value-right with tabular
// figures so the column of numbers aligns.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/error_state.dart';
import '../data/stats_providers.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final async = ref.watch(libraryStatsProvider);
    // Zero while the walk is in flight — it resolves in a frame or two
    // and a spinner on one row of a list reads as breakage.
    final usedBytes = ref.watch(storageUsageProvider).valueOrNull ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text(t.statsTitle)),
      body: async.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (s) => ContentGutter(
          builder: (context, gutter) => ListView(
            padding: EdgeInsets.only(
              left: gutter,
              right: gutter,
              bottom: AppSpacing.xl,
            ),
            children: [
              AppSectionHeader(t.statsLibrarySection),
              _Group(
                rows: [
                  (t.statsNovels, '${s.novels}'),
                  (t.statsSources, '${s.sources}'),
                  (t.statsChapters, '${s.chapters}'),
                  (t.statsCompleted, '${s.finishedNovels}'),
                ],
              ),
              AppSectionHeader(t.statsReadingSection),
              _Group(
                rows: [
                  (t.statsChaptersRead, '${s.chaptersRead}'),
                  (t.statsTimeRead, _formatDuration(t, s.timeRead)),
                ],
              ),
              AppSectionHeader(t.statsStorageSection),
              _Group(
                rows: [
                  (t.statsDownloaded, '${s.downloadedChapters}'),
                  (t.statsStorageUsed, _formatBytes(t, usedBytes)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Renders a duration the way a person would say it.
  ///
  /// Zero gets a word rather than "0m": a fresh install showing "0m
  /// read" looks like a broken counter, whereas "Not yet" reads as a
  /// state.
  /// Human-readable size, one decimal place from KB up.
  ///
  /// Binary units (1024) because that is what a file manager will show
  /// the user for the same folder, and a figure that disagrees with the
  /// one next to it reads as a bug.
  static String _formatBytes(AppLocalizations t, int bytes) {
    if (bytes < 1024) return t.statsBytes(bytes);
    final kb = bytes / 1024;
    if (kb < 1024) return t.statsKilobytes(kb.toStringAsFixed(1));
    final mb = kb / 1024;
    if (mb < 1024) return t.statsMegabytes(mb.toStringAsFixed(1));
    return t.statsGigabytes((mb / 1024).toStringAsFixed(2));
  }

  static String _formatDuration(AppLocalizations t, Duration d) {
    if (d < const Duration(minutes: 1)) return t.statsNoReadingTime;
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    return hours == 0
        ? t.statsMinutes(minutes)
        : t.statsHoursMinutes(hours, minutes);
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.rows});

  /// (label, value) pairs.
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: AppPanel(
        children: [
          for (final (label, value) in rows)
            AppListRow(
              title: label,
              trailing: Text(
                value,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
