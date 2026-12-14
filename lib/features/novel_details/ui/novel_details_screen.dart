// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Novel Details screen — Phase 4.3.
//
// Full-screen route (outside the shell) at
// `/novel/:novelId`. Reached by tapping a `NovelCard` in Source Detail —
// the tap handler calls `NovelLookupService.findOrCreate(...)` to ensure
// a `novels` row exists, then pushes here with the stable int id.
//
// Layout (CustomScrollView):
//   - Header sliver: 120-dp cover + title/author/status + genre chips
//   - Add-to-library button row
//   - Collapsible description section
//   - Chapter list (sliver list)
//
// Error UX (cache-aware degradation):
//   - First load fails → inline `ErrorState`
//   - Refresh fails with cached data → toast + Retry, keep prior view
//
// Tapping a chapter row currently shows a placeholder toast — the
// Reader lands in Phase 3.

import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/utils/search_normalize.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_selection_bar.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/continue_reading_button.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/image_preview.dart';
import '../../../widgets/network_aware_loader.dart';
import '../../../widgets/novel_cover.dart';
import '../../../widgets/plugin_error_toast.dart';
import '../../../widgets/plugin_icon.dart';
import '../../../widgets/swipe_reveal.dart';
import '../../cloudflare/ui/cloudflare_error_state.dart';
import '../../../widgets/chapter_selection_bars.dart';
import '../../downloads/data/download_service.dart';
import '../../downloads/ui/chapter_download_button.dart';
import '../../downloads/ui/remove_downloads.dart';
import '../../reader/data/reader_notifier.dart' show textDirectionForLanguage;
import '../../webview/ui/site_webview_screen.dart';
import '../data/novel_details_notifier.dart';
import 'chapter_options_sheet.dart';
import '../../../widgets/app_sheet/app_sheets.dart';
import '../../migrate/data/migration_service.dart';
import '../data/novel_lookup_service.dart';

/// Chapters eligible for the "download next" bulk action: **unread** AND
/// not already downloaded / queued / downloading, returned in the given
/// reading order (source ascending). The caller takes the first N. Pure so
/// the eligibility rule is unit-tested independent of the widget.
List<int> nextDownloadableChapterIds(
  List<ChapterEntity> readingOrder,
  Map<int, DownloadStatus> statuses,
) {
  final out = <int>[];
  for (final c in readingOrder) {
    if (c.isRead) continue;
    final s = statuses[c.id];
    if (s == DownloadStatus.done ||
        s == DownloadStatus.queued ||
        s == DownloadStatus.downloading) {
      continue;
    }
    out.add(c.id);
  }
  return out;
}

class NovelDetailsScreen extends ConsumerStatefulWidget {
  const NovelDetailsScreen({super.key, required this.novelId});

  final int novelId;

  @override
  ConsumerState<NovelDetailsScreen> createState() => _NovelDetailsScreenState();
}

class _NovelDetailsScreenState extends ConsumerState<NovelDetailsScreen>
    with PluginErrorToastMixin<NovelDetailsScreen> {
  bool _descriptionExpanded = false;

  /// Whether the Continue button shows its words (folds while scrolling).
  final ValueNotifier<bool> _fabExtended = ValueNotifier<bool>(true);

  /// Per-novel chapter Filter / Sort / Display preferences (edited via
  /// the [showChapterOptionsSheet]). Reading order (source ascending) is
  /// always preserved separately for the Continue FAB. Persisted per novel
  /// in `novels.chapterPrefs` — seeded from the row on first load
  /// ([_prefsSeeded]) and saved on every change.
  ChapterPrefs _chapterPrefs = const ChapterPrefs();

  /// Latches once the persisted prefs have seeded [_chapterPrefs] from the
  /// novel row, so a rebuild never clobbers the user's in-session edits.
  bool _prefsSeeded = false;

  /// Chapter search — toggled by the header search icon. Matches the
  /// chapter name (case-insensitive contains) OR the chapter number.
  bool _chapterSearchExpanded = false;
  String _chapterQuery = '';
  final _chapterSearchController = TextEditingController();
  final _chapterSearchFocus = FocusNode();

  void _toggleChapterSearch() {
    setState(() {
      _chapterSearchExpanded = !_chapterSearchExpanded;
      if (!_chapterSearchExpanded) {
        _chapterSearchController.clear();
        _chapterQuery = '';
      }
    });
    if (_chapterSearchExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _chapterSearchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _chapterSearchController.dispose();
    _chapterSearchFocus.dispose();
    _fabExtended.dispose();
    super.dispose();
  }

  /// Set of currently-selected chapter ids. Empty == normal mode; any
  /// member == selection mode (chip / AppBar swaps to the selection
  /// variant). Lives in screen state because it's purely UI — different
  /// users with the same novel data would have different selections.
  final Set<int> _selectedChapterIds = <int>{};
  bool get _isSelectionMode => _selectedChapterIds.isNotEmpty;

  /// Applies the user's filter + sort to [readingOrder] (which arrives
  /// sourceOrder-ascending from the Drift stream). [downloaded] maps
  /// chapterId → whether that chapter's file is downloaded, needed for
  /// the Downloaded filter.
  List<ChapterEntity> _applyPrefs(
    List<ChapterEntity> readingOrder,
    Set<int> downloadedIds,
    String query,
  ) {
    Iterable<ChapterEntity> out = readingOrder;

    // ── Search (name or chapter number) — Arabic-aware normalization ──
    final q = normalizeForSearch(query);
    if (q.isNotEmpty) {
      out = out.where((c) {
        if (normalizeForSearch(c.name).contains(q)) return true;
        final n = c.chapterNumber;
        if (n != null) {
          final numStr = n == n.roundToDouble()
              ? n.toInt().toString()
              : n.toString();
          if (numStr.contains(q)) return true;
        }
        return false;
      });
    }

    // ── Filter ──
    switch (_chapterPrefs.unread) {
      case ChapterFilterTri.include:
        out = out.where((c) => !c.isRead);
      case ChapterFilterTri.exclude:
        out = out.where((c) => c.isRead);
      case ChapterFilterTri.off:
        break;
    }
    switch (_chapterPrefs.bookmarked) {
      case ChapterFilterTri.include:
        out = out.where((c) => c.isBookmarked);
      case ChapterFilterTri.exclude:
        out = out.where((c) => !c.isBookmarked);
      case ChapterFilterTri.off:
        break;
    }
    switch (_chapterPrefs.downloaded) {
      case ChapterFilterTri.include:
        out = out.where((c) => downloadedIds.contains(c.id));
      case ChapterFilterTri.exclude:
        out = out.where((c) => !downloadedIds.contains(c.id));
      case ChapterFilterTri.off:
        break;
    }

    final list = out.toList();

    // ── Sort ──
    // Direction is always baked into an explicit comparator rather than a
    // post-sort `.reversed`. Reversing looks correct only when the input
    // is a clean total order; the moment the source order has gaps,
    // duplicates, or nulls (or we add a secondary key), a blind reverse
    // mis-places exactly the ambiguous rows — which is what "some
    // chapters not in their place" was. Comparator-based sort with a
    // deterministic tiebreak is what LNReader does in SQL (`ORDER BY
    // position ASC|DESC`); we do the equivalent in Dart so we keep the
    // live Drift stream without re-querying on every sort flip.
    final asc = _chapterPrefs.sortAscending;
    int srcOrder(ChapterEntity c) => c.sourceOrder ?? 1 << 30;
    switch (_chapterPrefs.sortKey) {
      case ChapterSortKey.source:
        list.sort((a, b) {
          final cmp = srcOrder(a).compareTo(srcOrder(b));
          // Tiebreak on insertion id so equal/absent source orders keep
          // a stable, repeatable position instead of shuffling.
          if (cmp != 0) return asc ? cmp : -cmp;
          return asc ? a.id.compareTo(b.id) : b.id.compareTo(a.id);
        });
        return list;
      case ChapterSortKey.number:
        // Chapters with NO number always sort LAST, in both directions
        // (a reverse would have flung them to the top in descending).
        // Equal numbers tiebreak on source order, then on id — id is the
        // only column guaranteed unique, so the comparator is always a
        // strict total order. That matters because sourceOrder can
        // collide (a chapter dropped from the source lingers in the DB
        // with a stale order that a newer chapter now reuses); without
        // the id fallback those rows would sort non-deterministically.
        list.sort((a, b) {
          final an = a.chapterNumber;
          final bn = b.chapterNumber;
          if (an != null && bn != null) {
            final cmp = an.compareTo(bn);
            if (cmp != 0) return asc ? cmp : -cmp;
          } else if (an == null && bn != null) {
            return 1;
          } else if (an != null && bn == null) {
            return -1;
          }
          final cmpSrc = srcOrder(a).compareTo(srcOrder(b));
          if (cmpSrc != 0) return cmpSrc;
          return a.id.compareTo(b.id);
        });
        return list;
    }
  }

  /// The chapter to resume — computed from READING order (not the
  /// display sort): an in-progress chapter if any, else the first
  /// unread, else the last (all read → re-read). Null when empty.
  ChapterEntity? _continueTarget(List<ChapterEntity> readingOrder) {
    if (readingOrder.isEmpty) return null;
    ChapterEntity? inProgress;
    for (final c in readingOrder) {
      if (!c.isRead && c.scrollPosition > 0 && c.scrollPosition < 0.95) {
        final cur = c.lastReadAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final best =
            inProgress?.lastReadAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        if (inProgress == null || cur.isAfter(best)) inProgress = c;
      }
    }
    if (inProgress != null) return inProgress;
    for (final c in readingOrder) {
      if (!c.isRead) return c;
    }
    return readingOrder.last;
  }

  Future<void> _refresh() async {
    await ref.read(novelDetailsProvider(widget.novelId).notifier).refresh();
  }

  /// Opens this novel's site in an in-app WebView so the user can sign in
  /// (e.g. kolnovel gates chapter text behind a free account). Captured
  /// cookies persist to the shared jar for the host, so the source is
  /// authenticated afterward; on success we refresh to pick up the now-
  /// readable content. Same global action as on Source Detail.
  Future<void> _openInWebView(String novelUrl) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final uri = Uri.tryParse(novelUrl);
    if (uri == null || uri.host.isEmpty) {
      messenger?.showErrorToast(t.sourceWebViewUnavailable);
      return;
    }
    final saved = await openSiteWebView(context, uri);
    if (!mounted) return;
    if (saved == true) {
      messenger?.showInfoToast(t.sourceWebViewSignedIn);
      await ref.read(novelDetailsProvider(widget.novelId).notifier).refresh();
    }
  }

  /// True while adding runs a merge / copy from a same-named novel: the
  /// Add button shows progress and can't be pressed twice.
  bool _libraryBusy = false;

  /// A tap is being handled, from its first await (the duplicate lookup)
  /// on: a second tap then would open the duplicate sheet twice and could
  /// run the move twice.
  bool _toggling = false;

  Future<void> _toggleLibrary(bool current) async {
    if (_toggling) return;
    _toggling = true;
    try {
      await _toggleLibraryOnce(current);
    } finally {
      _toggling = false;
    }
  }

  Future<void> _toggleLibraryOnce(bool current) async {
    final notifier = ref.read(novelDetailsProvider(widget.novelId).notifier);
    final novel = ref
        .read(novelDetailsProvider(widget.novelId))
        .valueOrNull
        ?.novel;
    if (current || novel == null) {
      await notifier.setInLibrary(!current);
      return;
    }
    // The same story already in the library — saved from another source,
    // or from this source's old address — is offered first: move its
    // progress here, copy it, or keep both. (Mihon asks the same.)
    final duplicates = await ref
        .read(novelLookupServiceProvider)
        .libraryNovelsTitled(novel.title, excludeId: novel.id);
    if (!mounted) return;
    if (duplicates.isEmpty) {
      await notifier.setInLibrary(true);
      return;
    }
    final other = duplicates.first;
    final t = AppLocalizations.of(context);
    final otherSource =
        (await ref.read(pluginInstallerProvider).get(other.sourceId))?.name ??
        other.sourceId;
    if (!mounted) return;
    final choice = await showAppActionSheet<_DuplicateChoice>(
      context: context,
      title: t.duplicateNovelTitle,
      message: t.duplicateNovelBody(other.title, otherSource),
      actions: [
        AppSheetAction(
          value: _DuplicateChoice.move,
          label: t.duplicateNovelMove,
          icon: Icons.drive_file_move_outline,
        ),
        AppSheetAction(
          value: _DuplicateChoice.copy,
          label: t.duplicateNovelCopy,
          icon: Icons.content_copy_outlined,
        ),
        AppSheetAction(
          value: _DuplicateChoice.add,
          label: t.duplicateNovelAddAnyway,
          icon: Icons.bookmark_add_outlined,
        ),
      ],
    );
    if (choice == null || !mounted) return;
    if (choice == _DuplicateChoice.add) {
      await notifier.setInLibrary(true);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _libraryBusy = true);
    try {
      final migration = await ref.read(migrationServiceProvider.future);
      // The other novel's reading state, history and categories land on
      // this one by chapter number; the migration also puts it in the
      // library. "Move" retires the other copy, "Copy" keeps it.
      final outcome = await migration.migrate(
        source: other,
        targetPluginId: novel.sourceId,
        targetUrl: novel.url,
        targetTitle: novel.title,
        targetCoverUrl: novel.coverUrl,
        keepSource: choice == _DuplicateChoice.copy,
      );
      if (outcome.success) {
        messenger.showInfoToast(
          choice == _DuplicateChoice.move
              ? t.duplicateNovelMoved(otherSource)
              : t.duplicateNovelCopied(otherSource),
        );
      } else {
        messenger.showErrorToast(
          (mounted ? connectionErrorMessage(context, outcome.cause) : null) ??
              (outcome.failure == MigrationFailure.loadTarget
                  ? t.migrateFailedLoadTarget
                  : t.migrateFailedApply),
        );
      }
    } finally {
      if (mounted) setState(() => _libraryBusy = false);
    }
  }

  // ─── Selection-mode plumbing ────────────────────────────────────────

  void _toggleChapterSelection(int chapterId) {
    setState(() {
      if (_selectedChapterIds.contains(chapterId)) {
        _selectedChapterIds.remove(chapterId);
      } else {
        _selectedChapterIds.add(chapterId);
      }
    });
  }

  void _exitSelection() {
    if (_selectedChapterIds.isEmpty) return;
    setState(_selectedChapterIds.clear);
  }

  void _selectAll(List<ChapterEntity> chapters) {
    setState(() {
      _selectedChapterIds
        ..clear()
        ..addAll(chapters.map((c) => c.id));
    });
  }

  void _invertSelection(List<ChapterEntity> chapters) {
    setState(() {
      final allIds = chapters.map((c) => c.id).toSet();
      final inverted = allIds.difference(_selectedChapterIds);
      _selectedChapterIds
        ..clear()
        ..addAll(inverted);
    });
  }

  Future<void> _applyMarkRead(bool isRead) async {
    final ids = _selectedChapterIds.toList(growable: false);
    _exitSelection();
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .setChaptersRead(ids, isRead);
  }

  Future<void> _applyBookmark(bool isBookmarked) async {
    final ids = _selectedChapterIds.toList(growable: false);
    _exitSelection();
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .setChaptersBookmark(ids, isBookmarked);
  }

  Future<void> _applyMarkPreviousFromSelection() async {
    if (_selectedChapterIds.length != 1) return;
    final pivotId = _selectedChapterIds.first;
    _exitSelection();
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .markPreviousChaptersRead(pivotId);
  }

  /// Multi-select Download — only enqueues chapters that aren't
  /// already in the `done` state. If every selected chapter is already
  /// downloaded the BottomAppBar shows a Delete icon instead and routes
  /// to [_applyDeleteFromSelection].
  Future<void> _applyDownloadFromSelection(
    Map<int, DownloadStatus> statuses,
  ) async {
    final toEnqueue = _selectedChapterIds
        .where((id) => statuses[id] != DownloadStatus.done)
        .toList(growable: false);
    _exitSelection();
    if (toEnqueue.isEmpty) return;
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.enqueueMany(toEnqueue);
  }

  Future<void> _applyDeleteFromSelection() async {
    await confirmAndRemoveDownloads(
      context,
      ref,
      _selectedChapterIds.toList(growable: false),
      onConfirmed: _exitSelection,
    );
  }

  Future<void> _downloadOne(int chapterId) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.enqueue(chapterId);
  }

  Future<void> _cancelDownload(int chapterId) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.cancel(chapterId);
  }

  Future<void> _retryDownload(int chapterId) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.retry(chapterId);
  }

  Future<void> _removeDownload(int chapterId) async {
    await confirmAndRemoveDownloads(context, ref, [chapterId]);
  }

  /// Bulk-download the next unread, not-yet-downloaded chapters in reading
  /// order (source ascending). Asks how many (5 / 10 / 25 / custom) first.
  /// [dlMap] is the captured per-chapter download-status map from `build`.
  Future<void> _downloadNext(
    List<ChapterEntity> readingOrder,
    Map<int, DownloadStatus> dlMap,
  ) async {
    final t = AppLocalizations.of(context);
    final eligible = nextDownloadableChapterIds(readingOrder, dlMap);
    if (eligible.isEmpty) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showInfoToast(t.chapterDownloadNextNone);
      return;
    }
    final count = await _pickDownloadCount();
    if (count == null || !mounted) return;
    final ids = eligible.take(count).toList(growable: false);
    if (ids.isEmpty) return;
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.enqueueMany(ids);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showInfoToast(t.chapterDownloadNextQueued(ids.length));
  }

  /// Count picker: 5 / 10 / 25 / Custom. Returns the chosen count, or null
  /// if dismissed. "Custom" chains a number sheet.
  Future<int?> _pickDownloadCount() async {
    final t = AppLocalizations.of(context);
    const presets = [5, 10, 25];
    final picked = await showAppActionSheet<int>(
      context: context,
      title: t.chapterDownloadNextTitle,
      actions: [
        for (final n in presets)
          AppSheetAction(
            value: n,
            label: t.chapterDownloadNextCount(n),
            icon: Icons.download_outlined,
          ),
        // -1 sentinel → ask for the number.
        AppSheetAction(
          value: -1,
          label: t.chapterDownloadNextCustom,
          icon: Icons.tune,
        ),
      ],
    );
    if (picked == null) return null;
    if (picked != -1) return picked;
    if (!mounted) return null;
    return _promptCustomCount();
  }

  /// Number sheet for the "Custom…" choice. Returns a positive count, or
  /// null when dismissed (the sheet only confirms a positive number).
  Future<int?> _promptCustomCount() async {
    final t = AppLocalizations.of(context);
    final text = await showAppTextInputSheet(
      context: context,
      title: t.chapterDownloadNextCustomTitle,
      hint: t.chapterDownloadNextCustomHint,
      confirmLabel: t.chapterDownloadNextConfirm,
      keyboardType: TextInputType.number,
      validate: (v) => (int.tryParse(v) ?? 0) > 0,
    );
    return text == null ? null : int.parse(text);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncState = ref.watch(novelDetailsProvider(widget.novelId));

    // Broken plugin → persistent Disable-source banner (excludes
    // network + Cloudflare, which have their own surfaces).
    maybeShowPluginErrorToast(asyncState);

    // Cache-aware: when refresh fails AND prior data exists, toast.
    // Prefer the localized "no internet" line when the error looks like
    // a network failure so the user can tell a transient disconnect
    // apart from a real source problem. Plugin failures are skipped —
    // the banner above owns that case.
    //
    // `!next.isLoading` is load-bearing: `AsyncLoading.copyWithPrevious(AsyncError)`
    // preserves `hasError == true`, so without this guard tapping Retry
    // while already in error fires the toast TWICE — once on the
    // loading-from-error transition and once on the final error.
    // Toasts dedupe identical messages so repeated retries replace rather
    // than stack.
    ref.listen<AsyncValue<NovelDetailsState>>(
      novelDetailsProvider(widget.novelId),
      (prev, next) {
        if (next.hasError &&
            next.valueOrNull != null &&
            !next.isLoading &&
            !isDisableablePluginError(next.error)) {
          ScaffoldMessenger.maybeOf(context)?.showErrorToast(
            connectionErrorMessage(context, next.error) ??
                t.novelDetailsRefreshFailed,
            actionLabel: t.sourceDetailRetry,
            onAction: _refresh,
          );
        }
      },
    );

    final cached = asyncState.valueOrNull;

    // When there's no cached data, LOADING must win over error —
    // otherwise tapping the inline ErrorState's Retry keeps the same
    // error screen on for the whole network attempt, because
    // `notifier.refresh` sets `AsyncLoading.copyWithPrevious(AsyncError)`
    // which still reports `hasError == true`. Reordering so the loading
    // branch short-circuits first lets `NetworkAwareLoader` (with its
    // "Retrying…" caption) take over the second Retry is tapped, then
    // settle back to either content or — if the second attempt also
    // fails — the ErrorState.
    if (cached == null) {
      if (asyncState.isLoading) {
        return Scaffold(appBar: AppBar(), body: const NetworkAwareLoader());
      }
      if (asyncState.hasError) {
        final cfUrl = cloudflareUrlFromError(asyncState.error);
        if (cfUrl != null) {
          return Scaffold(
            appBar: AppBar(),
            body: CloudflareErrorState(url: cfUrl, onSolved: _refresh),
          );
        }
        return Scaffold(
          appBar: AppBar(),
          body: ErrorState(
            message:
                connectionErrorMessage(context, asyncState.error) ??
                t.novelDetailsLoadFailed,
            details: asyncState.error.toString(),
            retryLabel: t.sourceDetailRetry,
            onRetry: _refresh,
          ),
        );
      }
      // Defensive fallback: any "no value, no error, not loading"
      // shape Riverpod's AsyncValue can theoretically expose lands
      // on the loader rather than an empty body.
      return Scaffold(appBar: AppBar(), body: const NetworkAwareLoader());
    }

    // Chapter list comes from the live Drift stream (not the notifier's
    // one-shot snapshot) so read / bookmark / progress indicators
    // update the instant the Reader writes them — no manual refresh.
    // Falls back to the notifier's chapters for the very first frame
    // before the stream's initial emission lands.
    // Seed the per-novel chapter prefs from the persisted value ONCE, the
    // first frame the novel row is available. Assigning the field (not
    // setState) means THIS build already renders the saved filter/sort, so
    // there's no flash of the default view.
    if (!_prefsSeeded) {
      _prefsSeeded = true;
      final saved = ChapterPrefs.decode(cached.novel.chapterPrefs);
      if (saved != null) _chapterPrefs = saved;
    }

    final liveChapters =
        ref.watch(novelChaptersProvider(widget.novelId)).valueOrNull ??
        cached.chapters;
    // Live in-library flag (Drift stream) so a removal made elsewhere —
    // notably the Library multi-select "Remove" — flips the header to "Add
    // to library" without the non-autoDispose notifier cache going stale.
    // Falls back to the cached value for the first frame before the stream.
    final inLibrary =
        ref.watch(novelInLibraryProvider(widget.novelId)).valueOrNull ??
        cached.novel.inLibrary;
    // Download status map — watched ONCE here (not per-row inside the
    // SliverList builder, which is an anti-pattern that re-subscribes
    // during layout and was a real source of scroll jank). The per-row
    // builder reads from this captured map instead.
    final dlMap =
        ref.watch(downloadStatusesProvider).valueOrNull ??
        const <int, DownloadStatus>{};
    final downloadedIds = <int>{
      for (final e in dlMap.entries)
        if (e.value == DownloadStatus.done) e.key,
    };
    // `liveChapters` is reading order (sourceOrder asc) — used for the
    // Continue target. `displayChapters` applies the user's search +
    // filter + sort and drives the rendered list.
    final displayChapters = _applyPrefs(
      liveChapters,
      downloadedIds,
      _chapterQuery,
    );
    // chapter-id → row index, for the SliverList's findChildIndexCallback.
    // The chapter rows are keyed by `chapter.id`; without this map Flutter
    // can't locate a keyed child's NEW slot after a sort flip, so it
    // reuses element slots by position. The nested Dismissible (a
    // StatefulWidget holding drag/animation state) then stays glued to a
    // slot instead of following its chapter — which is exactly why a
    // handful of on-screen rows appeared "out of place" when sorting
    // source-descending. With stable keys + this lookup, Flutter MOVES
    // the existing elements to their reversed slots instead.
    final chapterRowIndexById = <int, int>{
      for (var i = 0; i < displayChapters.length; i++) displayChapters[i].id: i,
    };
    final continueTarget = _continueTarget(liveChapters);
    final anyProgress = liveChapters.any(
      (c) => c.isRead || c.scrollPosition > 0,
    );

    // Stale selection entries (chapter ids no longer present, e.g.
    // after a refresh that removed a chapter) — drop them so the
    // selection AppBar's count stays honest. Pruning mutates state, so
    // it must NOT happen inline in build (that desyncs the AppBar vs the
    // bottom bar within a frame). Detect here, mutate post-frame with
    // setState. The stale id is harmless for this frame — it's already
    // filtered out of `displayChapters`.
    final liveIds = liveChapters.map((c) => c.id).toSet();
    if (_selectedChapterIds.any((id) => !liveIds.contains(id))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(
          () => _selectedChapterIds.removeWhere((id) => !liveIds.contains(id)),
        );
      });
    }

    // Back-button while in selection mode exits selection instead of
    // popping the route.
    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelectionMode) _exitSelection();
      },
      child: Scaffold(
        appBar: _isSelectionMode
            ? _buildSelectionAppBar(context, displayChapters)
            : AppBar(
                title: Text(cached.novel.title),
                actions: [
                  // Sign in / open this novel's site in a WebView — the
                  // same global action as Source Detail. Opens the novel's
                  // own URL (its host) so captured login cookies
                  // authenticate the source for chapter reads.
                  IconButton(
                    icon: const Icon(Icons.public),
                    tooltip: t.sourceWebViewOpen,
                    onPressed: () => _openInWebView(cached.novel.url),
                  ),
                  // Refresh — same handler as pull-to-refresh, but
                  // always present as a click target for desktop. While
                  // a refresh is in flight (`asyncState.isLoading` from
                  // a Retry tap on the cached-refresh toast, or a
                  // pull-to-refresh), swap the glyph for a spinner so
                  // the user knows their action took. Without this the
                  // toast-Retry path felt as silent as the inline
                  // one did before the build-branch reorder above.
                  IconButton(
                    icon: asyncState.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: AdaptiveProgressIndicator(),
                          )
                        : const Icon(Icons.refresh),
                    tooltip: AppLocalizations.of(context).updatesRefreshing,
                    onPressed: asyncState.isLoading ? null : _refresh,
                  ),
                ],
              ),
        bottomNavigationBar: _isSelectionMode
            ? _buildSelectionBottomBar(context, displayChapters)
            : null,
        // Continue / Start-reading FAB — resumes the in-progress or
        // next-unread chapter. Hidden in selection mode + when the
        // novel has no chapters.
        floatingActionButton: (_isSelectionMode || continueTarget == null)
            ? null
            : ContinueReadingButton(
                label: anyProgress
                    ? t.novelDetailsContinue
                    : t.novelDetailsStartReading,
                icon: anyProgress
                    ? Icons.play_arrow_rounded
                    : Icons.menu_book_outlined,
                extended: _fabExtended,
                onPressed: () => context.push('/reader/${continueTarget.id}'),
              ),
        body: Builder(
          builder: (context) {
            final headerSlivers = <Widget>[
              SliverToBoxAdapter(
                child: _Header(
                  novel: cached.novel.copyWith(inLibrary: inLibrary),
                  onToggleLibrary: () => _toggleLibrary(inLibrary),
                  libraryBusy: _libraryBusy,
                ),
              ),
              SliverToBoxAdapter(
                child: _DescriptionSection(
                  description: cached.novel.description,
                  language: cached.novel.language,
                  expanded: _descriptionExpanded,
                  onToggle: () => setState(
                    () => _descriptionExpanded = !_descriptionExpanded,
                  ),
                ),
              ),
            ];
            final chapterSlivers = <Widget>[
              SliverToBoxAdapter(
                child: _ChaptersHeader(
                  count: liveChapters.length,
                  hasActiveFilter: _chapterPrefs.hasActiveFilter,
                  searchExpanded: _chapterSearchExpanded,
                  onToggleSearch: _toggleChapterSearch,
                  onDownloadNext: () => _downloadNext(liveChapters, dlMap),
                  onOpenOptions: () => showChapterOptionsSheet(
                    context,
                    prefs: _chapterPrefs,
                    onChanged: (p) {
                      setState(() => _chapterPrefs = p);
                      // Persist per novel so reopening restores this view.
                      ref
                          .read(novelDetailsProvider(widget.novelId).notifier)
                          .setChapterPrefs(p.encode());
                    },
                  ),
                ),
              ),
              if (_chapterSearchExpanded)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: TextField(
                      controller: _chapterSearchController,
                      focusNode: _chapterSearchFocus,
                      onChanged: (v) => setState(() => _chapterQuery = v),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: t.chapterSearchHint,
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _chapterQuery.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                tooltip: t.commonClear,
                                onPressed: () {
                                  _chapterSearchController.clear();
                                  setState(() => _chapterQuery = '');
                                },
                              ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ),
              if (displayChapters.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Center(
                      child: Text(
                        // Distinguish "novel has no chapters" from
                        // "search / filter hid them all".
                        liveChapters.isEmpty
                            ? t.novelDetailsNoChapters
                            : t.chapterSearchNoResults,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                )
              else
                // Fixed-extent list (every row sized to one measured
                // prototype) so scrollbar-drag is O(1). With variable-
                // height rows Flutter must lay out every intervening row
                // to resolve a jumpTo, freezing the UI on long novels
                // (flutter #52207 / #97087). `prototypeItem` (vs a
                // hardcoded itemExtent) keeps it correct under text
                // scaling. Rows are kept uniform: 1-line title + date,
                // and partial-read progress is a bottom OVERLAY (below)
                // rather than an extra column child.
                SliverPrototypeExtentList(
                  prototypeItem: const _ChapterRowPrototype(),
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) {
                      final chapter = displayChapters[i];
                      final selected = _selectedChapterIds.contains(chapter.id);
                      // Swipe gestures are disabled while in selection
                      // mode so they don't fight the tap-to-toggle path.
                      final notifier = ref.read(
                        novelDetailsProvider(widget.novelId).notifier,
                      );
                      final downloadStatus = dlMap[chapter.id];
                      return _ChapterRow(
                        // Stable identity key so a sort/reverse MOVES this
                        // row's element (and its Dismissible state) to the
                        // new slot rather than rebinding a recycled slot to
                        // a different chapter.
                        key: ValueKey<int>(chapter.id),
                        chapter: chapter,
                        isSelected: selected,
                        selecting: _isSelectionMode,
                        downloadStatus: downloadStatus,
                        displayMode: _chapterPrefs.display,
                        onTap: () {
                          if (_isSelectionMode) {
                            _toggleChapterSelection(chapter.id);
                          } else {
                            context.push('/reader/${chapter.id}');
                          }
                        },
                        onLongPress: () => _toggleChapterSelection(chapter.id),
                        onDownload: _isSelectionMode
                            ? null
                            : () => _downloadOne(chapter.id),
                        onCancelDownload: _isSelectionMode
                            ? null
                            : () => _cancelDownload(chapter.id),
                        onRetryDownload: _isSelectionMode
                            ? null
                            : () => _retryDownload(chapter.id),
                        onRemoveDownload: _isSelectionMode
                            ? null
                            : () => _removeDownload(chapter.id),
                        onSwipeMarkRead: _isSelectionMode
                            ? null
                            : () => notifier.setChapterRead(
                                chapter.id,
                                !chapter.isRead,
                              ),
                        onSwipeBookmark: _isSelectionMode
                            ? null
                            : () => notifier.setChapterBookmark(
                                chapter.id,
                                !chapter.isBookmarked,
                              ),
                      );
                    },
                    childCount: displayChapters.length,
                    // Locate a keyed row's new index after the list
                    // reorders (sort flip / filter). O(1) via the map
                    // built each rebuild. Returning null lets Flutter
                    // treat the key as newly-appeared.
                    findChildIndexCallback: (key) {
                      if (key is! ValueKey<int>) return null;
                      return chapterRowIndexById[key.value];
                    },
                  ),
                ),
              // While Continue floats over the list, the list scrolls far
              // enough to bring its last chapter out from under it (its
              // download / bookmark icons were unreachable).
              if (!_isSelectionMode && continueTarget != null)
                const SliverToBoxAdapter(
                  child: SizedBox(height: 56 + kFloatingActionButtonMargin),
                ),
            ];
            if (!isTwoPane(context)) {
              return CollapseFabOnScroll(
                extended: _fabExtended,
                child: RefreshIndicator.adaptive(
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    slivers: [...headerSlivers, ...chapterSlivers],
                  ),
                ),
              );
            }
            // Wide window: the novel (cover, details, description) on
            // the start side, scrolling on its own, beside the chapter
            // list — Mihon's tablet layout. (UI/UX batch 2, decision 1.)
            final paneWidth = math.min(
              420.0,
              MediaQuery.sizeOf(context).width * 0.4,
            );
            return Row(
              children: [
                SizedBox(
                  width: paneWidth,
                  child: CustomScrollView(slivers: headerSlivers),
                ),
                const VerticalDivider(width: 1, thickness: 1),
                // Only the chapter list folds the Continue button — it
                // floats over this pane, not over the novel's details.
                Expanded(
                  child: CollapseFabOnScroll(
                    extended: _fabExtended,
                    child: RefreshIndicator.adaptive(
                      onRefresh: _refresh,
                      child: CustomScrollView(slivers: chapterSlivers),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Slim selection-mode AppBar — close + count + overflow only. The
  /// main actions (Mark read / Mark unread / Bookmark / Mark previous /
  /// Download) live in the `BottomAppBar` (see [_buildSelectionBottomBar])
  /// where they fit better on mobile + tablet + desktop without
  /// crowding the top bar.
  PreferredSizeWidget _buildSelectionAppBar(
    BuildContext context,
    List<ChapterEntity> chapters,
  ) {
    return AppSelectionTopBar(
      count: _selectedChapterIds.length,
      // Every VISIBLE chapter: ids picked before a search narrowed the
      // list must not turn "Select all" into "Select none".
      allSelected:
          chapters.isNotEmpty &&
          chapters.every((c) => _selectedChapterIds.contains(c.id)),
      onExit: _exitSelection,
      onSelectAll: () => _selectAll(chapters),
      onInvert: () => _invertSelection(chapters),
    );
  }

  /// Bottom action bar — visible only in selection mode. Holds the
  /// primary chapter actions (read, unread, bookmark toggle, mark
  /// previous, download placeholder). Wrapped in `SafeArea` so the
  /// row clears gesture insets on phones with home indicators.
  Widget _buildSelectionBottomBar(
    BuildContext context,
    List<ChapterEntity> chapters,
  ) {
    final selectedChapters = chapters
        .where((c) => _selectedChapterIds.contains(c.id))
        .toList(growable: false);
    final statuses =
        ref.watch(downloadStatusesProvider).valueOrNull ??
        const <int, DownloadStatus>{};
    return ChapterSelectionActionBar(
      allBookmarked:
          selectedChapters.isNotEmpty &&
          selectedChapters.every((c) => c.isBookmarked),
      allDownloaded:
          selectedChapters.isNotEmpty &&
          selectedChapters.every((c) => statuses[c.id] == DownloadStatus.done),
      onMarkRead: () => _applyMarkRead(true),
      onMarkUnread: () => _applyMarkRead(false),
      onBookmark: _applyBookmark,
      showMarkPrevious: true,
      onMarkPrevious: _selectedChapterIds.length == 1
          ? _applyMarkPreviousFromSelection
          : null,
      onDownload: () => _applyDownloadFromSelection(statuses),
      onRemoveDownloads: _applyDeleteFromSelection,
    );
  }
}

// ─── Header (cover + metadata + add-to-library) ──────────────────────

/// Resolves a novel's `sourceId` to its installed plugin — powers the
/// source badge beside the status. Null while loading, or if the plugin
/// was uninstalled after the novel was saved (badge falls back to the id).
final _sourcePluginProvider = FutureProvider.autoDispose
    .family<PluginEntity?, String>((ref, sourceId) {
      return ref.watch(pluginInstallerProvider).get(sourceId);
    });

class _Header extends ConsumerWidget {
  const _Header({
    required this.novel,
    required this.onToggleLibrary,
    this.libraryBusy = false,
  });

  final NovelEntity novel;
  final VoidCallback onToggleLibrary;

  /// Adding is merging or copying a same-named novel's progress.
  final bool libraryBusy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final genres = _decodeGenres(novel.genres);
    final plugin = ref.watch(_sourcePluginProvider(novel.sourceId)).valueOrNull;
    final sourceName = plugin?.name ?? novel.sourceId;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  // Tap the cover → full-screen zoomable preview. Only
                  // interactive when there's an image to show.
                  child: GestureDetector(
                    onTap: (novel.coverUrl?.isNotEmpty ?? false)
                        ? () => showCoverPreview(
                            context,
                            novelId: novel.id,
                            coverUrl: novel.coverUrl,
                            title: novel.title,
                            heroTag: 'novel-cover-${novel.id}',
                          )
                        : null,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      child: Hero(
                        tag: 'novel-cover-${novel.id}',
                        child: NovelCover(
                          coverUrl: novel.coverUrl,
                          title: novel.title,
                          novelId: novel.id,
                          memCacheWidth: 480,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tap → global search for this title across every
                    // source; long-press → copy the title to the clipboard.
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => context.push(
                        '/search?q=${Uri.encodeQueryComponent(novel.title)}',
                      ),
                      onLongPress: () {
                        Clipboard.setData(ClipboardData(text: novel.title));
                        ScaffoldMessenger.maybeOf(
                          context,
                        )?.showInfoToast(t.novelTitleCopied);
                      },
                      child: Text(
                        novel.title,
                        style: Theme.of(context).textTheme.titleLarge,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (novel.author != null && novel.author!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        novel.author!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    // Artist (illustrator) — only when present AND distinct
                    // from the author, so we don't print the same name twice.
                    if (novel.artist != null &&
                        novel.artist!.isNotEmpty &&
                        novel.artist != novel.author) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        novel.artist!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    // Status + which source/extension this novel came from.
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _StatusBadge(status: novel.status),
                        _SourceBadge(
                          name: sourceName,
                          iconUrl: plugin?.iconPath,
                          sourceId: plugin?.id,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          // Add-to-library / In-library toggle button — full width so it
          // anchors the header.
          SizedBox(
            width: double.infinity,
            child: novel.inLibrary
                ? FilledButton.tonalIcon(
                    icon: const Icon(Icons.bookmark),
                    label: Text(t.novelDetailsInLibrary),
                    onPressed: onToggleLibrary,
                  )
                : FilledButton.icon(
                    icon: libraryBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: AdaptiveProgressIndicator(),
                          )
                        : const Icon(Icons.bookmark_add_outlined),
                    label: Text(t.novelDetailsAddToLibrary),
                    onPressed: libraryBusy ? null : onToggleLibrary,
                  ),
          ),
          if (genres.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [for (final g in genres) _GenreChip(label: g)],
            ),
          ],
        ],
      ),
    );
  }

  static List<String> _decodeGenres(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.cast<String>();
    } catch (_) {
      /* fall through */
    }
    return const [];
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final label = switch (status?.toLowerCase()) {
      'ongoing' => t.novelStatusOngoing,
      'completed' => t.novelStatusCompleted,
      'hiatus' => t.novelStatusHiatus,
      'licensed' => t.novelStatusLicensed,
      'cancelled' || 'canceled' => t.novelStatusCancelled,
      'publishing finished' ||
      'publishing_finished' ||
      'publishingfinished' => t.novelStatusPublishingFinished,
      _ => t.novelStatusUnknown,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

/// Small pill showing the source/extension a novel came from — its icon
/// (from the repo) + name — rendered next to the status badge.
class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.name, this.iconUrl, this.sourceId});

  final String name;
  final String? iconUrl;
  final String? sourceId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PluginIcon(url: iconUrl, pluginId: sourceId, size: 14),
          const SizedBox(width: 6),
          Text(
            name,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _GenreChip extends StatelessWidget {
  const _GenreChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

// ─── Description (collapsible) ────────────────────────────────────────

class _DescriptionSection extends StatelessWidget {
  const _DescriptionSection({
    required this.description,
    required this.language,
    required this.expanded,
    required this.onToggle,
  });

  final String? description;

  /// Source novel's content language (`ar`, `en`, …) — the description
  /// body wraps in this direction so Arabic text reads RTL even when
  /// the app UI is set to English.
  final String? language;
  final bool expanded;
  final VoidCallback onToggle;

  static const int _collapsedMaxLines = 4;

  @override
  Widget build(BuildContext context) {
    if (description == null || description!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final contentDirection = textDirectionForLanguage(language);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.novelDetailsDescription,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),
          AnimatedSize(
            duration: AppMotion.short,
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: Directionality(
              textDirection: contentDirection,
              child: Text(
                description!,
                maxLines: expanded ? null : _collapsedMaxLines,
                overflow: expanded
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          // Only show the toggle if the description is long enough to
          // benefit. We approximate "long enough" as > 200 chars — a
          // perfect calculation would need a TextPainter measurement.
          if (description!.length > 200)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onToggle,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  expanded ? t.novelDetailsCollapse : t.novelDetailsExpand,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Chapters section ────────────────────────────────────────────────

class _ChaptersHeader extends StatelessWidget {
  const _ChaptersHeader({
    required this.count,
    required this.hasActiveFilter,
    required this.searchExpanded,
    required this.onToggleSearch,
    required this.onOpenOptions,
    required this.onDownloadNext,
  });

  final int count;

  /// Whether any chapter filter is active — tints the options button
  /// so the user can tell at a glance the list is filtered.
  final bool hasActiveFilter;
  final bool searchExpanded;
  final VoidCallback onToggleSearch;
  final VoidCallback onOpenOptions;

  /// Opens the "download next N unread chapters" picker.
  final VoidCallback onDownloadNext;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      // Wide where the title starts, narrow where the icon buttons end
      // (they carry their own touch padding) — in reading direction.
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Text(
            t.novelDetailsChapters,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(width: AppSpacing.sm),
          if (count > 0)
            Text(
              '$count',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          const Spacer(),
          if (count > 0) ...[
            IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: t.chapterDownloadNextTooltip,
              onPressed: onDownloadNext,
            ),
            IconButton(
              icon: Icon(searchExpanded ? Icons.search_off : Icons.search),
              tooltip: t.chapterSearchTooltip,
              onPressed: onToggleSearch,
            ),
            IconButton(
              icon: Icon(
                Icons.tune,
                color: hasActiveFilter ? scheme.primary : null,
              ),
              tooltip: t.chapterOptionsTooltip,
              onPressed: onOpenOptions,
            ),
          ],
        ],
      ),
    );
  }
}

/// Renders a single chapter row in Novel Details.
///
/// Visual states:
///   - **Read**: title is line-through + dimmed.
///   - **Bookmarked**: trailing bookmark icon in the brand `primary` colour.
///   - **Reading (partial)**: thin `LinearProgressIndicator` under the row
///     when `0 < scrollPosition < 0.95 && !isRead`.
///   - **Selected**: `ListTile.selected = true` paints the row in
///     `primaryContainer`. Used while the parent is in multi-select mode.
///
/// Interactions are owned by the parent — this widget just renders and
/// delegates. When `onSwipeMarkRead`/`onSwipeBookmark` are non-null, the
/// row is wrapped in a `Dismissible` that lets the user swipe-toggle:
///   - **Swipe start → end** (LTR: rightward, RTL: leftward) toggles read
///   - **Swipe end → start** toggles bookmark
/// Both callbacks are passed `null` while the screen is in selection
/// mode so the swipe gestures don't fight the tap-to-toggle path.
class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    super.key,
    required this.chapter,
    required this.isSelected,
    this.selecting = false,
    required this.onTap,
    required this.onLongPress,
    this.displayMode = ChapterDisplayMode.sourceTitle,
    this.downloadStatus,
    this.onDownload,
    this.onCancelDownload,
    this.onRetryDownload,
    this.onRemoveDownload,
    this.onSwipeMarkRead,
    this.onSwipeBookmark,
  });

  final ChapterEntity chapter;
  final bool isSelected;

  /// The list is in selection mode: show the [SelectionMark].
  final bool selecting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  /// How to render the chapter's title — the source's scraped name, or
  /// a normalised "Chapter N".
  final ChapterDisplayMode displayMode;

  /// Download status of this chapter (null = not in the queue at all).
  final DownloadStatus? downloadStatus;

  /// Tapped when no row exists in `downloads` yet.
  final VoidCallback? onDownload;

  /// Tapped while status is `queued` / `downloading`.
  final VoidCallback? onCancelDownload;

  /// Tapped while status is `failed` / `cancelled`.
  final VoidCallback? onRetryDownload;

  /// Tapped while status is `done`.
  final VoidCallback? onRemoveDownload;

  final VoidCallback? onSwipeMarkRead;
  final VoidCallback? onSwipeBookmark;

  static const double _partialReadThreshold = 0.95;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dimmed = chapter.isRead;
    final partial =
        !chapter.isRead &&
        chapter.scrollPosition > 0 &&
        chapter.scrollPosition < _partialReadThreshold;

    final subtitleParts = <String>[];
    if (chapter.dateUpload != null) {
      subtitleParts.add(_formatDate(context, chapter.dateUpload!));
    }

    // Title per display mode. "Chapter number" mode normalises the row
    // to "Chapter N" (trimming trailing `.0`), falling back to the
    // source name when the source didn't expose a number.
    String title = chapter.name;
    if (displayMode == ChapterDisplayMode.chapterNumber &&
        chapter.chapterNumber != null) {
      final n = chapter.chapterNumber!;
      final numStr = n == n.roundToDouble()
          ? n.toInt().toString()
          : n.toString();
      title = t.chapterNumberLabel(numStr);
    }

    final trailing = _buildTrailing(context, scheme);

    Widget tile = ListTile(
      selected: isSelected,
      selectedTileColor: AppTints.selected(scheme),
      // A read chapter is greyed and carries a small double check before
      // its title. Not a strike-through: that read as "deleted" and ran
      // through Arabic letters. Not a single check at the row's end
      // either: the download control there already uses a check for
      // "downloaded".
      title: Text.rich(
        TextSpan(
          children: [
            if (dimmed)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: Icon(
                    Icons.done_all_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                    semanticLabel: t.chapterReadMark,
                  ),
                ),
              ),
            TextSpan(text: title),
          ],
        ),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          // `onSurfaceVariant`, never `outline`: outline is a hairline
          // BORDER colour, and as text it measured 1.22:1 in light and
          // 1.38:1 in dark — read chapters all but vanished. This is
          // 5.1:1 and 7.7:1, past WCAG AA, and still visibly dimmer than
          // an unread title.
          color: dimmed ? scheme.onSurfaceVariant : null,
        ),
        // A fixed line count keeps every row the same height (the
        // prototype-extent list requires uniform rows): one line, or two
        // at large text, where one line held only a word or two.
        maxLines: _chapterTitleLines(context),
        overflow: TextOverflow.ellipsis,
      ),
      // Always render the subtitle slot so every row has the SAME
      // height as `_ChapterRowPrototype` — a prototype-extent list
      // pins the slot height from the prototype, so a row with no
      // subtitle (chapter has no `dateUpload` AND no progress) used to
      // be shorter than the slot, producing visible dead space below
      // every row and stretching partial-read rows via
      // `Stack(StackFit.expand)` so the progress bar floated detached
      // from the tile content. Empty string still reserves the
      // bodySmall line-height.
      subtitle: Text(
        subtitleParts.join(' · '),
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      trailing: trailing,
      onTap: onTap,
      onLongPress: onLongPress,
    );

    // Wrap in Dismissible when swipe callbacks are provided (i.e., the
    // screen is NOT in selection mode). `confirmDismiss` returns false
    // so the row snaps back to its position after triggering the action.
    if (onSwipeMarkRead != null && onSwipeBookmark != null) {
      tile = Dismissible(
        key: ValueKey('chapter-row-${chapter.id}'),
        direction: DismissDirection.horizontal,
        background: SwipeReveal(
          alignment: AlignmentDirectional.centerStart,
          color: scheme.primaryContainer,
          onColor: scheme.onPrimaryContainer,
          icon: Icons.check_circle_outline,
          label: AppLocalizations.of(context).chapterSwipeMarkRead,
          iconLeading: true,
        ),
        secondaryBackground: SwipeReveal(
          alignment: AlignmentDirectional.centerEnd,
          color: scheme.secondaryContainer,
          onColor: scheme.onSecondaryContainer,
          icon: Icons.bookmark_add_outlined,
          label: AppLocalizations.of(context).chapterSwipeBookmark,
          iconLeading: false,
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            onSwipeMarkRead!();
          } else {
            onSwipeBookmark!();
          }
          // Snap back — we never actually want to remove the row from
          // the list. Drift stream updates pick up the DB change.
          return false;
        },
        child: tile,
      );
    }

    // Partial-read progress is a bottom-edge OVERLAY, not an extra column
    // child, so every row stays the same height for the prototype-extent
    // list. `StackFit.expand` makes `tile` fill the fixed-height slot.
    if (!partial) return tile;
    return Stack(
      fit: StackFit.expand,
      children: [
        tile,
        PositionedDirectional(
          start: AppSpacing.lg,
          end: AppSpacing.lg,
          bottom: 0,
          child: LinearProgressIndicator(
            value: chapter.scrollPosition,
            minHeight: 2,
            backgroundColor: scheme.surfaceContainerHighest,
            color: scheme.primary,
          ),
        ),
      ],
    );
  }

  /// Trailing slot — bookmark icon (if bookmarked) plus a small
  /// download-status icon. The download icon's appearance + on-tap
  /// behaviour switches on the current [downloadStatus]:
  ///   - null         → idle download glyph, taps [onDownload]
  ///   - queued       → animated hourglass, taps [onCancelDownload]
  ///   - downloading  → spinner, taps [onCancelDownload]
  ///   - done         → check-disc in primary, taps [onRemoveDownload]
  ///   - failed       → red retry, taps [onRetryDownload]
  ///   - cancelled    → outlined refresh, taps [onRetryDownload]
  /// Hidden entirely when no callback is provided (selection-mode).
  Widget? _buildTrailing(BuildContext context, ColorScheme scheme) {
    final bookmark = chapter.isBookmarked
        ? Icon(Icons.bookmark, color: scheme.primary, size: 20)
        : null;
    // While selecting, the download control's slot shows the selection
    // mark instead — the same as on Updates.
    final download = selecting
        ? SelectionMark(selected: isSelected)
        : _buildDownloadIcon(context, scheme);
    if (bookmark == null && download == null) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (bookmark != null) ...[
          bookmark,
          if (download != null) const SizedBox(width: 4),
        ],
        ?download,
      ],
    );
  }

  Widget? _buildDownloadIcon(BuildContext context, ColorScheme scheme) {
    if (onDownload == null) return null; // selection mode hides the icon
    return ChapterDownloadButton(
      status: downloadStatus,
      onDownload: onDownload,
      onCancel: onCancelDownload,
      onRetry: onRetryDownload,
      onRemove: onRemoveDownload,
    );
  }

  static String _formatDate(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).toString();
    return _chapterDateFormat(locale).format(date);
  }
}

/// Sizing prototype for [SliverPrototypeExtentList] — gives every chapter
/// row one uniform, measured height. Mirrors the height-determining parts
/// of [_ChapterRow] (a 1-line title + a 1-line subtitle); leading/trailing
/// widgets are shorter than the two-line text so they don't affect a
/// ListTile's height. Using a prototype (rather than a hardcoded
/// `itemExtent`) keeps the row height correct as the user's text scale
/// changes.
/// Lines a chapter title may take: two once the user's text is large.
int _chapterTitleLines(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.3 ? 2 : 1;

class _ChapterRowPrototype extends StatelessWidget {
  const _ChapterRowPrototype();

  @override
  Widget build(BuildContext context) {
    final lines = _chapterTitleLines(context);
    return ListTile(
      title: Text(
        lines == 2 ? 'Chapter\nChapter' : 'Chapter',
        maxLines: lines,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      subtitle: Text('date', style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

/// Per-locale `DateFormat` cache. Constructing a `DateFormat` parses the
/// locale's date pattern — cheap once, but ruinous when done per row
/// during a fast scrollbar drag through a thousand-chapter list. We
/// build each locale's formatter once and reuse it.
final Map<String, DateFormat> _chapterDateFormatCache = {};

DateFormat _chapterDateFormat(String locale) {
  return _chapterDateFormatCache.putIfAbsent(locale, () {
    try {
      return DateFormat.yMMMd(locale);
    } catch (_) {
      // intl may not have the locale's date pattern bundled; fall back.
      return DateFormat.yMMMd();
    }
  });
}

// `_SwipeReveal` moved to the shared `lib/widgets/swipe_reveal.dart`
// (`SwipeReveal`) — the History feed reuses it for swipe-to-remove.

/// What to do when the novel being added is already in the library under
/// the same name.
enum _DuplicateChoice { move, copy, add }
