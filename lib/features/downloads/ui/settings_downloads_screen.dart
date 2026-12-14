// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Downloads.
//
// One thing to configure and one action:
//   1. WHERE chapters (and backups) are kept — a folder the user picks.
//   2. "Find downloaded chapters" — re-attach files already in that folder
//      to this device's library, which is what makes downloads survive a
//      reinstall (each novel folder carries an `index.json` of natural
//      keys, so files written by a previous install still match).
//
// On Android the folder MUST be chosen before anything can be downloaded:
// there is no writable, user-visible default there. Desktop defaults to
// `<Documents>/Waraq`, and iOS has exactly one possible location (the
// app's Documents folder, browsable in the Files app), so the picker is
// hidden there.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/settings/update_preferences.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_info_note.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/content_width.dart';
import '../data/download_service.dart';
import '../data/reindex_status.dart';
import '../../library/data/category_service.dart';
import '../../library/ui/category_scope_sheet.dart';
import '../../local_source/data/local_library_service.dart';
import '../data/storage_location_service.dart';
import '../../../widgets/app_sheet/app_sheets.dart';

class SettingsDownloadsScreen extends ConsumerStatefulWidget {
  const SettingsDownloadsScreen({super.key});

  @override
  ConsumerState<SettingsDownloadsScreen> createState() =>
      _SettingsDownloadsScreenState();
}

class _SettingsDownloadsScreenState
    extends ConsumerState<SettingsDownloadsScreen> {
  String _location = '';
  bool _configured = false;
  bool _busy = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = await ref.read(chapterStoreProvider.future);
    if (!mounted) return;
    setState(() {
      _location = store.displayLocation;
      _configured = store.isReady;
      _loaded = true;
    });
  }

  Future<void> _pickFolder() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      // The picker lives in the service, for both platforms. Assigning
      // it from here is what left first-run setup on desktop with a
      // button that did nothing — the service is shared, so onboarding
      // only worked if the user had opened THIS screen first.
      final picked = await ref
          .read(storageLocationServiceProvider)
          .pick(dialogTitle: t.downloadsLocationSection);
      if (!mounted) return;
      if (picked == null) return; // cancelled
      // The store is derived from the saved root, so it must be rebuilt.
      ref.invalidate(chapterStoreProvider);
      messenger?.showInfoToast(t.downloadsLocationChanged);
    } catch (_) {
      if (!mounted) return;
      messenger?.showErrorToast(t.downloadsLocationFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  /// Imports novels the user placed in the `local/` folder themselves.
  Future<void> _scanLocal() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      final service = await ref.read(localLibraryServiceProvider.future);
      final result = await ref
          .read(reindexStatusProvider.notifier)
          .track(service.scan);
      if (!mounted) return;
      messenger?.showInfoToast(t.settingsLocalScanDone(result.novels));
    } catch (_) {
      if (!mounted) return;
      messenger?.showErrorToast(t.downloadsRescanFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rescan() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      final service = await ref.read(downloadServiceProvider.future);
      // Through the tracker so the top-of-app banner reflects a manual
      // reindex too — otherwise a long SAF walk looks like a frozen
      // settings screen.
      final result = await ref
          .read(reindexStatusProvider.notifier)
          .track(service.reindexStorage);
      if (!mounted) return;
      if (result == null) {
        // The folder could not be READ. Reporting "0 found" would imply
        // an empty folder and invite the user to re-download everything.
        messenger?.showErrorToast(t.downloadsRescanFailed);
        return;
      }
      // Both halves are worth reporting: the second tells the user why a
      // chapter they thought was saved just stopped being marked as such.
      final parts = <String>[
        if (result.novelsImported > 0)
          t.downloadsReindexImported(result.novelsImported),
        if (result.attached > 0) t.downloadsRescanDone(result.attached),
        if (result.removed > 0) t.downloadsReindexRemoved(result.removed),
        if (result.duplicatesDeleted > 0)
          t.downloadsReindexDuplicates(result.duplicatesDeleted),
      ];
      messenger?.showInfoToast(
        parts.isEmpty ? t.downloadsReindexNothing : parts.join(' · '),
      );
    } catch (_) {
      if (!mounted) return;
      messenger?.showErrorToast(t.downloadsRescanFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _autoCheckLabel(AppLocalizations t, DownloadCheckFrequency f) =>
      switch (f) {
        DownloadCheckFrequency.never => t.settingsAutoCheckNever,
        DownloadCheckFrequency.everyLaunch => t.settingsAutoCheckLaunch,
        DownloadCheckFrequency.hourly => t.settingsAutoCheckHourly,
        DownloadCheckFrequency.daily => t.settingsAutoCheckDaily,
      };

  Future<void> _pickAutoCheck(
    BuildContext context,
    DownloadCheckFrequency current,
  ) async {
    final t = AppLocalizations.of(context);
    final picked = await showAppChoiceSheet<DownloadCheckFrequency>(
      context: context,
      title: t.settingsAutoCheck,
      message: t.settingsAutoCheckSubtitle,
      selected: current,
      choices: [
        for (final f in DownloadCheckFrequency.values)
          AppSheetChoice(value: f, label: _autoCheckLabel(t, f)),
      ],
    );
    if (picked == null) return;
    await ref
        .read(appSettingsServiceProvider)
        .setDownloadCheckFrequency(picked);
  }

  static String _keepReadLabel(AppLocalizations t, int value) =>
      switch (value) {
        < 0 => t.settingsKeepReadChaptersOff,
        0 => t.settingsKeepReadChaptersImmediate,
        _ => t.settingsKeepReadChaptersKeep(value),
      };

  /// Offered as a short list rather than a stepper: the meaningful
  /// values are few, and "Never" is a state rather than a quantity, so
  /// stepping from -1 to 0 to 1 would read as nonsense.
  Future<void> _pickKeepRead(BuildContext context, int current) async {
    final t = AppLocalizations.of(context);
    const options = [-1, 0, 1, 2, 5, 10];
    final picked = await showAppChoiceSheet<int>(
      context: context,
      title: t.settingsKeepReadChapters,
      message: t.settingsKeepReadChaptersSubtitle,
      selected: current,
      choices: [
        for (final v in options)
          AppSheetChoice(value: v, label: _keepReadLabel(t, v)),
      ],
    );
    if (picked == null) return;
    await ref.read(appSettingsServiceProvider).setKeepReadChapters(picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final canPick = ref.read(storageLocationServiceProvider).supportsPicker;
    final parallelLimit =
        ref.watch(parallelSourceLimitProvider).valueOrNull ?? 3;
    final chapterLimit =
        ref.watch(parallelChapterLimitProvider).valueOrNull ?? 3;
    final downloadAhead = ref.watch(downloadAheadProvider).valueOrNull ?? 0;
    final keepRead = ref.watch(keepReadChaptersProvider).valueOrNull ?? -1;
    final autoCheck =
        ref.watch(downloadCheckFrequencyProvider).valueOrNull ??
        DownloadCheckFrequency.hourly;
    final downloadNew =
        ref.watch(downloadNewChaptersProvider).valueOrNull ?? false;
    final downloadScope =
        ref.watch(downloadNewCategoriesProvider).valueOrNull ??
        const CategoryScope();
    final categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <CategoryEntity>[];

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsDownloads)),
      body: !_loaded
          ? const Center(child: AdaptiveProgressIndicator())
          : ContentGutter(
              maxWidth: ContentWidths.settings,
              builder: (context, gutter) => ListView(
                padding: (const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xl,
                )).add(EdgeInsets.symmetric(horizontal: gutter)),
                children: [
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(bottom: AppSpacing.md),
                      child: LinearProgressIndicator(),
                    ),

                  AppSectionHeader(t.downloadsLocationSection),
                  AppPanel(
                    children: [
                      AppListRow(
                        title: _configured
                            ? t.downloadsLocationCurrent
                            : t.downloadsLocationNotSet,
                        subtitle: _configured ? _location : null,
                        leadingIcon: Icons.folder_outlined,
                        trailing: canPick
                            ? const Icon(Icons.chevron_right)
                            : null,
                        onTap: (_busy || !canPick) ? null : _pickFolder,
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  AppPanel(
                    children: [
                      AppListRow(
                        title: t.settingsDownloadImages,
                        subtitle: t.settingsDownloadImagesSubtitle,
                        leadingIcon: Icons.image_outlined,
                        trailing: AdaptiveSwitch(
                          value:
                              ref
                                  .watch(downloadChapterImagesProvider)
                                  .valueOrNull ??
                              true,
                          onChanged: (v) => ref
                              .read(appSettingsServiceProvider)
                              .setDownloadChapterImages(v),
                        ),
                      ),
                      AppListRow(
                        title: t.settingsDownloadAhead,
                        subtitle: t.settingsDownloadAheadSubtitle,
                        leadingIcon: Icons.fast_forward_outlined,
                        trailing: _StepperControl(
                          value: downloadAhead,
                          min: 0,
                          max: 10,
                          zeroLabel: t.settingsDownloadAheadOff,
                          onChanged: (v) => ref
                              .read(appSettingsServiceProvider)
                              .setDownloadAhead(v),
                        ),
                      ),
                      AppListRow(
                        title: t.settingsParallelDownloads,
                        subtitle: t.settingsParallelDownloadsSubtitle,
                        leadingIcon: Icons.dynamic_feed_outlined,
                        trailing: _StepperControl(
                          value: parallelLimit,
                          min: 1,
                          max: 5,
                          onChanged: (v) => ref
                              .read(appSettingsServiceProvider)
                              .setParallelSourceLimit(v),
                        ),
                      ),
                      // The one that actually decides how fast a single
                      // novel downloads. Capped at 3 because that is how
                      // many runtimes a plugin may hold in the worker —
                      // asking for more would just queue inside it.
                      AppListRow(
                        title: t.settingsParallelChapters,
                        subtitle: t.settingsParallelChaptersSubtitle,
                        leadingIcon: Icons.layers_outlined,
                        trailing: _StepperControl(
                          value: chapterLimit,
                          min: 1,
                          max: 3,
                          onChanged: (v) => ref
                              .read(appSettingsServiceProvider)
                              .setParallelChapterLimit(v),
                        ),
                      ),
                    ],
                  ),

                  // Mihon's "Download new chapters": what a library update
                  // finds is queued as it finishes.
                  const SizedBox(height: AppSpacing.lg),
                  AppPanel(
                    children: [
                      AppListRow(
                        title: t.settingsDownloadNewChapters,
                        subtitle: t.settingsDownloadNewChaptersSubtitle,
                        leadingIcon: Icons.new_releases_outlined,
                        trailing: AdaptiveSwitch(
                          value: downloadNew,
                          onChanged: (v) => ref
                              .read(appSettingsServiceProvider)
                              .setDownloadNewChapters(v),
                        ),
                      ),
                      // Only while it is on: a scope for a feature that is
                      // off is a control with nothing behind it.
                      if (downloadNew)
                        AppListRow(
                          title: t.categoriesTitle,
                          subtitle: describeCategoryScope(
                            t,
                            downloadScope,
                            categories,
                          ),
                          leadingIcon: Icons.label_outline,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => showCategoryScopeSheet(
                            context,
                            title: t.categoryScopeDownloadTitle,
                            scope: downloadNewCategoriesProvider,
                            update: ref
                                .read(appSettingsServiceProvider)
                                .updateDownloadNewCategories,
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  AppPanel(
                    children: [
                      AppListRow(
                        title: t.settingsKeepReadChapters,
                        subtitle: t.settingsKeepReadChaptersSubtitle,
                        leadingIcon: Icons.auto_delete_outlined,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _keepReadLabel(t, keepRead),
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: _busy
                            ? null
                            : () => _pickKeepRead(context, keepRead),
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  AppPanel(
                    children: [
                      AppListRow(
                        title: t.settingsAutoCheck,
                        subtitle: t.settingsAutoCheckSubtitle,
                        leadingIcon: Icons.published_with_changes_outlined,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _autoCheckLabel(t, autoCheck),
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: _busy
                            ? null
                            : () => _pickAutoCheck(context, autoCheck),
                      ),
                      AppListRow(
                        title: t.settingsLocalScan,
                        subtitle: t.settingsLocalScanSubtitle,
                        leadingIcon: Icons.folder_special_outlined,
                        onTap: (_busy || !_configured) ? null : _scanLocal,
                      ),
                      AppListRow(
                        title: t.downloadsRescanAction,
                        subtitle: t.downloadsRescanSubtitle,
                        leadingIcon: Icons.search,
                        onTap: (_busy || !_configured) ? null : _rescan,
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.md),
                  AppInfoNote(t.downloadsLocationNote),
                ],
              ),
            ),
    );
  }
}

/// Compact `−  N  +` control for a small integer range.
///
/// Chosen over a Slider because the range is five discrete values: a
/// slider implies a continuum and is fiddly to land exactly on 3.
class _StepperControl extends StatelessWidget {
  const _StepperControl({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.zeroLabel,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  /// Shown instead of "0" when the value is zero. A bare 0 reads as a
  /// quantity; "Off" reads as the state it actually is.
  final String? zeroLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove),
          iconSize: 18,
          tooltip: AppLocalizations.of(context).commonDecrease,
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: value == 0 && zeroLabel != null ? 34 : 20,
          child: Text(
            value == 0 && zeroLabel != null ? zeroLabel! : '$value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add),
          iconSize: 18,
          tooltip: AppLocalizations.of(context).commonIncrease,
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
