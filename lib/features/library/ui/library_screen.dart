// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Library tab — Phase 4.4 (2026-05-18, second polish pass).
//
// Surfaces (left → right in the AppBar):
//   - **Search**: expandable TextField, commit on Enter.
//   - **Filter**: sheet (responsive — bottom on phone, side panel
//     on desktop) with read-status / language / source pickers.
//   - **Sort**: PopupMenu (Title / Date added / Last read).
//   - **View toggle**: grid ↔ list.
//
// Below the AppBar: a Categories `TabBar` (always "All" first), one
// tab per user-defined category. The tab's content is the filtered +
// sorted novel list. Empty library shows a CTA; non-empty but
// filters-too-narrow shows a "no results" hint.
//
// Long-press a card → enters **multi-select** mode:
//   - AppBar collapses to "N selected" + close, select-all, invert.
//   - Floating BR action bar (responsive corner anchor) with:
//     Remove from library, Move to category, Mark as read.
//
// **Continue Reading FAB** appears at BR when no selection AND any
// library novel has history — tap → push that chapter's reader.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../core/utils/search_normalize.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/auto_direction_input.dart';
import '../../../widgets/app_selection_bar.dart';
import '../../../widgets/chapter_selection_bars.dart' show SelectionMark;
import '../../../widgets/content_width.dart';
import '../../../widgets/continue_reading_button.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_card.dart';
import '../../../widgets/novel_cover.dart';
import '../../updates/data/library_update_rules.dart';
import '../../updates/ui/start_library_update.dart';
import '../data/category_service.dart';
import '../data/library_providers.dart';
import 'library_filter_sheet.dart';
import '../../../widgets/app_sheet/app_sheets.dart';
import '../../../core/utils/logger.dart';
import '../../../widgets/app_toast.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  bool _searchExpanded = false;
  String _query = '';
  late final TextEditingController _searchController;
  late final FocusNode _searchFocus;

  /// Multi-select state. Empty = not in selection mode.
  final Set<int> _selectedNovelIds = <int>{};

  /// Whether the Continue button shows its words (folds while scrolling).
  final ValueNotifier<bool> _fabExtended = ValueNotifier<bool>(true);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchFocus = FocusNode();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _fabExtended.dispose();
    super.dispose();
  }

  void _expandSearch() {
    setState(() => _searchExpanded = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _collapseSearch() {
    _searchFocus.unfocus();
    _searchController.clear();
    setState(() {
      _searchExpanded = false;
      _query = '';
    });
  }

  void _enterSelection(int novelId) {
    setState(() {
      _selectedNovelIds
        ..clear()
        ..add(novelId);
    });
  }

  void _toggleSelection(int novelId) {
    setState(() {
      if (_selectedNovelIds.contains(novelId)) {
        _selectedNovelIds.remove(novelId);
      } else {
        _selectedNovelIds.add(novelId);
      }
    });
  }

  void _exitSelection() {
    setState(_selectedNovelIds.clear);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncNovels = ref.watch(libraryNovelsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final novelCategoriesAsync = ref.watch(novelCategoriesProvider);
    final viewMode =
        ref.watch(libraryViewModeProvider).valueOrNull ?? LibraryViewMode.grid;
    final sort =
        ref.watch(librarySortProvider).valueOrNull ?? LibrarySort.title;
    final readFilter =
        ref.watch(libraryReadFilterProvider).valueOrNull ??
        LibraryReadFilter.all;
    final langFilter =
        ref.watch(libraryLanguageFilterProvider).valueOrNull ??
        const <String>{};
    final pluginFilter =
        ref.watch(libraryPluginFilterProvider).valueOrNull ?? const <String>{};
    final statusFilter =
        ref.watch(libraryStatusFilterProvider).valueOrNull ?? const <String>{};
    final selectedCategoryId = ref.watch(libraryCategoryIdProvider).valueOrNull;
    final unreadCounts =
        ref.watch(libraryUnreadCountsProvider).valueOrNull ?? const {};
    final downloadedCounts =
        ref.watch(libraryDownloadedCountsProvider).valueOrNull ?? const {};
    final downloadedOnly =
        ref.watch(downloadedOnlyModeProvider).valueOrNull ?? false;
    final downloadedFilter =
        ref.watch(libraryDownloadedFilterProvider).valueOrNull ??
        TriState.ignored;
    final startedFilter =
        ref.watch(libraryStartedFilterProvider).valueOrNull ?? TriState.ignored;
    final bookmarkedFilter =
        ref.watch(libraryBookmarkedFilterProvider).valueOrNull ??
        TriState.ignored;
    final startedIds =
        ref.watch(libraryStartedIdsProvider).valueOrNull ?? const <int>{};
    final bookmarkedIds =
        ref.watch(libraryBookmarkedIdsProvider).valueOrNull ?? const <int>{};
    final continueTarget = ref.watch(continueReadingProvider).valueOrNull;
    final svc = ref.read(appSettingsServiceProvider);

    final categories = categoriesAsync.valueOrNull ?? const <CategoryEntity>[];
    final novelCategories =
        novelCategoriesAsync.valueOrNull ?? const <int, Set<int>>{};
    final hasCategories = categories.isNotEmpty;

    final inSelection = _selectedNovelIds.isNotEmpty;

    // Categories tab uses DefaultTabController so we wrap once when
    // there are categories — drives the AppBar bottom + body PageView.
    return PopScope(
      // While selecting, back means "stop selecting" — as in History and
      // Updates — not "leave the app" with the selection still up.
      canPop: !inSelection,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _exitSelection();
      },
      child: DefaultTabController(
        length: hasCategories ? categories.length + 1 : 1,
        // Persist the user's last-selected tab across rebuilds via the
        // initial-index hook.
        initialIndex: hasCategories
            ? _initialTabIndex(selectedCategoryId, categories)
            : 0,
        child: Scaffold(
          appBar: inSelection
              ? _buildSelectionAppBar(t, asyncNovels.valueOrNull ?? const [])
              : _buildNormalAppBar(t, viewMode, sort, svc),
          floatingActionButton: inSelection || continueTarget == null
              ? null
              // Lift the Continue-reading pill clear of the floating nav —
              // the shell's `extendBody` exposes the nav height here as
              // MediaQuery.padding.bottom (0 on the rail + in tests).
              : Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom,
                  ),
                  child: ContinueReadingButton(
                    label: t.libraryContinueReading,
                    icon: Icons.play_arrow_rounded,
                    extended: _fabExtended,
                    onPressed: () =>
                        context.push('/reader/${continueTarget.chapter.id}'),
                  ),
                ),
          body: CollapseFabOnScroll(
            extended: _fabExtended,
            child: asyncNovels.when(
              loading: () => const Center(child: AdaptiveProgressIndicator()),
              error: (e, _) => ErrorState(
                message: t.libraryLoadFailed,
                details: e.toString(),
                retryLabel: t.sourceDetailRetry,
                onRetry: () => ref.invalidate(libraryNovelsProvider),
              ),
              data: (novels) {
                if (novels.isEmpty) return const _LibraryEmptyState();
                if (hasCategories) {
                  // One tab body per category + "All" at index 0.
                  return TabBarView(
                    children: [
                      _buildList(
                        t: t,
                        novels: novels,
                        sort: sort,
                        viewMode: viewMode,
                        readFilter: readFilter,
                        langFilter: langFilter,
                        pluginFilter: pluginFilter,
                        statusFilter: statusFilter,
                        unreadCounts: unreadCounts,
                        downloadedCounts: downloadedCounts,
                        downloadedOnly: downloadedOnly,
                        downloadedFilter: downloadedFilter,
                        startedFilter: startedFilter,
                        bookmarkedFilter: bookmarkedFilter,
                        startedIds: startedIds,
                        bookmarkedIds: bookmarkedIds,
                        categoryFilter: null,
                        novelCategories: novelCategories,
                        onTabChanged: (id) => svc.setLibraryCategoryId(id),
                      ),
                      for (final c in categories)
                        _buildList(
                          t: t,
                          novels: novels,
                          sort: sort,
                          viewMode: viewMode,
                          readFilter: readFilter,
                          langFilter: langFilter,
                          pluginFilter: pluginFilter,
                          statusFilter: statusFilter,
                          unreadCounts: unreadCounts,
                          downloadedCounts: downloadedCounts,
                          downloadedOnly: downloadedOnly,
                          downloadedFilter: downloadedFilter,
                          startedFilter: startedFilter,
                          bookmarkedFilter: bookmarkedFilter,
                          startedIds: startedIds,
                          bookmarkedIds: bookmarkedIds,
                          categoryFilter: c.id,
                          novelCategories: novelCategories,
                          onTabChanged: (id) => svc.setLibraryCategoryId(id),
                        ),
                    ],
                  );
                }
                return _buildList(
                  t: t,
                  novels: novels,
                  sort: sort,
                  viewMode: viewMode,
                  readFilter: readFilter,
                  langFilter: langFilter,
                  pluginFilter: pluginFilter,
                  statusFilter: statusFilter,
                  unreadCounts: unreadCounts,
                  downloadedCounts: downloadedCounts,
                  downloadedOnly: downloadedOnly,
                  downloadedFilter: downloadedFilter,
                  startedFilter: startedFilter,
                  bookmarkedFilter: bookmarkedFilter,
                  startedIds: startedIds,
                  bookmarkedIds: bookmarkedIds,
                  categoryFilter: null,
                  novelCategories: novelCategories,
                  onTabChanged: (id) => svc.setLibraryCategoryId(id),
                );
              },
            ),
          ),
          // The bar's own SafeArea keeps it clear of the floating nav below
          // (the shell's `extendBody` exposes the nav's height as padding).
          bottomNavigationBar: inSelection
              ? _SelectionBottomBar(
                  selectedIds: _selectedNovelIds,
                  categories: categories,
                  onExit: _exitSelection,
                )
              : null,
        ),
      ),
    );
  }

  int _initialTabIndex(int? selectedId, List<CategoryEntity> categories) {
    if (selectedId == null) return 0;
    final idx = categories.indexWhere((c) => c.id == selectedId);
    return idx < 0 ? 0 : idx + 1;
  }

  Widget _buildList({
    required AppLocalizations t,
    required List<NovelEntity> novels,
    required LibrarySort sort,
    required LibraryViewMode viewMode,
    required LibraryReadFilter readFilter,
    required Set<String> langFilter,
    required Set<String> pluginFilter,
    required Set<String> statusFilter,
    required Map<int, int> unreadCounts,
    required Map<int, int> downloadedCounts,
    required bool downloadedOnly,
    required TriState downloadedFilter,
    required TriState startedFilter,
    required TriState bookmarkedFilter,
    required Set<int> startedIds,
    required Set<int> bookmarkedIds,
    required int? categoryFilter,
    required Map<int, Set<int>> novelCategories,
    required ValueChanged<int?> onTabChanged,
  }) {
    final filtered = _applyFilterAndSort(
      novels: novels,
      query: _query,
      sort: sort,
      readFilter: readFilter,
      langFilter: langFilter,
      pluginFilter: pluginFilter,
      statusFilter: statusFilter,
      unreadCounts: unreadCounts,
      downloadedCounts: downloadedCounts,
      downloadedOnly: downloadedOnly,
      downloadedFilter: downloadedFilter,
      startedFilter: startedFilter,
      bookmarkedFilter: bookmarkedFilter,
      startedIds: startedIds,
      bookmarkedIds: bookmarkedIds,
      categoryFilter: categoryFilter,
      novelCategories: novelCategories,
    );
    if (filtered.isEmpty) return _LibraryNoResults(query: _query);
    // While the Continue-reading button floats over the list, the list
    // scrolls far enough to bring its last row out from under it.
    final fabShown =
        _selectedNovelIds.isEmpty &&
        ref.watch(continueReadingProvider).valueOrNull != null;
    final bottomExtra = fabShown ? _kFabClearance : 0.0;
    final list = viewMode == LibraryViewMode.grid
        ? _LibraryGrid(
            novels: filtered,
            unreadCounts: unreadCounts,
            downloadedCounts: downloadedCounts,
            selectedIds: _selectedNovelIds,
            onTap: _handleTap,
            onLongPress: _enterSelection,
            bottomExtra: bottomExtra,
          )
        : _LibraryList(
            novels: filtered,
            unreadCounts: unreadCounts,
            downloadedCounts: downloadedCounts,
            selectedIds: _selectedNovelIds,
            onTap: _handleTap,
            onLongPress: _enterSelection,
            bottomExtra: bottomExtra,
          );
    // Pull to check for new chapters, as in Mihon: on a category tab just
    // that category (its include/exclude setting does not apply — the
    // user picked it), on All the whole library within that setting.
    return RefreshIndicator.adaptive(
      onRefresh: () => startLibraryUpdate(
        context,
        ref,
        categoryFilter == null
            ? const LibraryUpdateRequest.library()
            : LibraryUpdateRequest.category(categoryFilter),
      ),
      // Not while selecting: a pull there is a stray gesture, not a
      // request.
      notificationPredicate: (n) => _selectedNovelIds.isEmpty && n.depth == 0,
      child: list,
    );
  }

  void _handleTap(int novelId) {
    if (_selectedNovelIds.isNotEmpty) {
      _toggleSelection(novelId);
    } else {
      context.push('/novel/$novelId');
    }
  }

  PreferredSizeWidget _buildNormalAppBar(
    AppLocalizations t,
    LibraryViewMode viewMode,
    LibrarySort sort,
    AppSettingsService svc,
  ) {
    final hasCategories =
        ref.watch(categoriesProvider).valueOrNull?.isNotEmpty ?? false;
    final categories = ref.watch(categoriesProvider).valueOrNull ?? const [];
    return AppBar(
      title: _searchExpanded
          ? AutoDirectionInput(
              controller: _searchController,
              builder: (context, dir) => TextField(
                controller: _searchController,
                focusNode: _searchFocus,
                textDirection: dir,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: t.librarySearchHint,
                  isDense: true,
                  border: InputBorder.none,
                ),
                onSubmitted: (v) => setState(() => _query = v.trim()),
              ),
            )
          : Text(t.tabLibrary),
      actions: [
        if (_searchExpanded)
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: t.librarySearchClose,
            onPressed: _collapseSearch,
          )
        else ...[
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: t.librarySearch,
            onPressed: _expandSearch,
          ),
          IconButton(
            icon: const Icon(Icons.filter_list_outlined),
            tooltip: t.libraryFilterTitle,
            onPressed: () => showLibraryFilterSheet(context),
          ),
          _SortMenuButton(current: sort, onChanged: svc.setLibrarySort),
          IconButton(
            icon: Icon(
              viewMode == LibraryViewMode.grid
                  ? Icons.view_list_outlined
                  : Icons.grid_view_outlined,
            ),
            tooltip: viewMode == LibraryViewMode.grid
                ? t.libraryViewModeSwitchToList
                : t.libraryViewModeSwitchToGrid,
            onPressed: () => svc.setLibraryViewMode(
              viewMode == LibraryViewMode.grid
                  ? LibraryViewMode.list
                  : LibraryViewMode.grid,
            ),
          ),
        ],
      ],
      bottom: hasCategories
          ? TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: (i) {
                final id = i == 0 ? null : categories[i - 1].id;
                svc.setLibraryCategoryId(id);
              },
              tabs: [
                Tab(text: t.libraryCategoryAll),
                for (final c in categories) Tab(text: c.name),
              ],
            )
          : null,
    );
  }

  PreferredSizeWidget _buildSelectionAppBar(
    AppLocalizations t,
    List<NovelEntity> allNovels,
  ) {
    return AppSelectionTopBar(
      count: _selectedNovelIds.length,
      allSelected:
          allNovels.isNotEmpty &&
          allNovels.every((n) => _selectedNovelIds.contains(n.id)),
      onExit: _exitSelection,
      onSelectAll: () => setState(() {
        _selectedNovelIds.addAll(allNovels.map((n) => n.id));
      }),
      onInvert: () => setState(() {
        final inverted = allNovels
            .map((n) => n.id)
            .where((id) => !_selectedNovelIds.contains(id))
            .toSet();
        _selectedNovelIds
          ..clear()
          ..addAll(inverted);
      }),
    );
  }
}

/// Pure filter + sort. Lifted to file scope so the test suite can pin
/// the logic without spinning up Riverpod.
List<NovelEntity> _applyFilterAndSort({
  required List<NovelEntity> novels,
  required String query,
  required LibrarySort sort,
  required LibraryReadFilter readFilter,
  required Set<String> langFilter,
  required Set<String> pluginFilter,
  required Set<String> statusFilter,
  required Map<int, int> unreadCounts,
  required Map<int, int> downloadedCounts,
  required bool downloadedOnly,
  required TriState downloadedFilter,
  required TriState startedFilter,
  required TriState bookmarkedFilter,
  required Set<int> startedIds,
  required Set<int> bookmarkedIds,
  required int? categoryFilter,
  required Map<int, Set<int>> novelCategories,
}) {
  Iterable<NovelEntity> result = novels;
  if (query.isNotEmpty) {
    // Arabic-aware: fold diacritics + letter/digit variants on both sides
    // so "رواية" matches "رِوَايَة" and "أحمد" matches "احمد".
    final needle = normalizeForSearch(query);
    result = result.where((n) => normalizeForSearch(n.title).contains(needle));
  }
  if (downloadedOnly) {
    // Offline / metered mode: a novel with nothing on disk is not
    // openable without the network, so it is hidden rather than shown
    // as a row that fails when tapped.
    result = result.where((n) => (downloadedCounts[n.id] ?? 0) > 0);
  }
  // Tri-state dimensions. Each is a no-op when ignored, so the common
  // case costs one enum compare per novel.
  if (downloadedFilter != TriState.ignored) {
    result = result.where(
      (n) => downloadedFilter.matches((downloadedCounts[n.id] ?? 0) > 0),
    );
  }
  if (startedFilter != TriState.ignored) {
    result = result.where(
      (n) => startedFilter.matches(startedIds.contains(n.id)),
    );
  }
  if (bookmarkedFilter != TriState.ignored) {
    result = result.where(
      (n) => bookmarkedFilter.matches(bookmarkedIds.contains(n.id)),
    );
  }
  if (readFilter == LibraryReadFilter.hasUnread) {
    result = result.where((n) => (unreadCounts[n.id] ?? 0) > 0);
  } else if (readFilter == LibraryReadFilter.allRead) {
    result = result.where((n) => (unreadCounts[n.id] ?? 0) == 0);
  }
  if (langFilter.isNotEmpty) {
    result = result.where(
      (n) => n.language != null && langFilter.contains(n.language),
    );
  }
  if (pluginFilter.isNotEmpty) {
    result = result.where((n) => pluginFilter.contains(n.sourceId));
  }
  if (statusFilter.isNotEmpty) {
    result = result.where(
      (n) => n.status != null && statusFilter.contains(n.status!.toLowerCase()),
    );
  }
  if (categoryFilter != null) {
    result = result.where(
      (n) => novelCategories[n.id]?.contains(categoryFilter) ?? false,
    );
  }
  final list = result.toList(growable: false);
  switch (sort) {
    case LibrarySort.title:
      list.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    case LibrarySort.dateAdded:
      list.sort((a, b) {
        final aDate = a.dateAdded ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.dateAdded ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
    case LibrarySort.lastRead:
      list.sort((a, b) {
        final aDate =
            a.lastUpdateCheck ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate =
            b.lastUpdateCheck ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
  }
  return list;
}

class _SortMenuButton extends StatelessWidget {
  const _SortMenuButton({required this.current, required this.onChanged});

  final LibrarySort current;
  final ValueChanged<LibrarySort> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    String label(LibrarySort s) => switch (s) {
      LibrarySort.title => t.librarySortTitle,
      LibrarySort.dateAdded => t.librarySortDateAdded,
      LibrarySort.lastRead => t.librarySortLastRead,
    };
    return PopupMenuButton<LibrarySort>(
      icon: const Icon(Icons.sort_outlined),
      tooltip: t.librarySort,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final s in LibrarySort.values)
          PopupMenuItem(
            value: s,
            child: Row(
              children: [
                Icon(
                  s == current ? Icons.check : null,
                  size: 18,
                  color: scheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(label(s)),
              ],
            ),
          ),
      ],
    );
  }
}

/// An extended FAB's height plus its margin from the screen edge.
const double _kFabClearance = 56 + kFloatingActionButtonMargin;

class _LibraryGrid extends StatelessWidget {
  const _LibraryGrid({
    required this.novels,
    required this.unreadCounts,
    required this.downloadedCounts,
    required this.selectedIds,
    required this.onTap,
    required this.onLongPress,
    this.bottomExtra = 0,
  });

  final List<NovelEntity> novels;
  final Map<int, int> unreadCounts;
  final Map<int, int> downloadedCounts;
  final Set<int> selectedIds;
  final ValueChanged<int> onTap;
  final ValueChanged<int> onLongPress;

  /// Room for a floating button over the list's end.
  final double bottomExtra;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      // Bottom inset clears the floating nav (a transparent
      // bottomNavigationBar under `extendBody`, whose height Flutter exposes
      // as MediaQuery.padding.bottom); 0 on the desktop rail + in tests.
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg + MediaQuery.paddingOf(context).bottom + bottomExtra,
      ),
      gridDelegate: NovelGridDelegate.of(context),
      itemCount: novels.length,
      itemBuilder: (ctx, i) {
        final novel = novels[i];
        return NovelCard(
          title: novel.title,
          coverUrl: novel.coverUrl,
          novelId: novel.id,
          unreadCount: unreadCounts[novel.id] ?? 0,
          downloadedCount: downloadedCounts[novel.id] ?? 0,
          selected: selectedIds.contains(novel.id),
          onTap: () => onTap(novel.id),
          onLongPress: () => onLongPress(novel.id),
        );
      },
    );
  }
}

class _LibraryList extends StatelessWidget {
  const _LibraryList({
    required this.novels,
    required this.unreadCounts,
    required this.downloadedCounts,
    required this.selectedIds,
    required this.onTap,
    required this.onLongPress,
    this.bottomExtra = 0,
  });

  final List<NovelEntity> novels;
  final Map<int, int> unreadCounts;
  final Map<int, int> downloadedCounts;
  final Set<int> selectedIds;
  final ValueChanged<int> onTap;
  final ValueChanged<int> onLongPress;

  /// Room for a floating button over the list's end.
  final double bottomExtra;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return ContentGutter(
      builder: (context, gutter) => ListView.separated(
        padding: EdgeInsets.fromLTRB(
          gutter + AppSpacing.lg,
          AppSpacing.sm,
          gutter + AppSpacing.lg,
          AppSpacing.sm + MediaQuery.paddingOf(context).bottom + bottomExtra,
        ),
        itemCount: novels.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (ctx, i) {
          final novel = novels[i];
          final isSelected = selectedIds.contains(novel.id);
          final unread = unreadCounts[novel.id] ?? 0;
          return Semantics(
            selected: isSelected,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onTap(novel.id),
              onLongPress: () => onLongPress(novel.id),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected ? AppTints.selected(scheme) : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: NovelCover(
                            coverUrl: novel.coverUrl,
                            title: novel.title,
                            novelId: novel.id,
                            memCacheWidth: 120,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            novel.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (novel.author != null && novel.author!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                novel.author!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (unread > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: text.labelSmall?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    // Picked rows carry a mark, not just a tint — the same
                    // mark as Novel details and Updates.
                    if (selectedIds.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.sm),
                      SelectionMark(selected: isSelected),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SelectionBottomBar extends ConsumerWidget {
  const _SelectionBottomBar({
    required this.selectedIds,
    required this.categories,
    required this.onExit,
  });

  final Set<int> selectedIds;
  final List<CategoryEntity> categories;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return AppSelectionBar(
      actions: [
        AppSelectionAction(
          icon: Icons.bookmark_remove_outlined,
          label: t.librarySelectionRemove,
          // At once, with Undo — removing is reversible (the novels'
          // chapters, progress and categories stay), so it doesn't ask.
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final ids = Set<int>.from(selectedIds);
            final remove = ref.read(removeFromLibraryProvider);
            final restore = ref.read(restoreToLibraryProvider);
            try {
              await remove(ids);
            } catch (e) {
              log.w('[library] remove failed: $e');
              messenger.showErrorToast(t.libraryRemoveFailed);
              return;
            }
            onExit();
            messenger.showUndoToast(
              t.libraryRemovedCount(ids.length),
              undoLabel: t.commonUndo,
              onUndo: () => unawaited(
                restore(ids).catchError((Object e) {
                  log.w('[library] undo remove failed: $e');
                  messenger.showErrorToast(t.libraryRestoreFailed);
                }),
              ),
            );
          },
        ),
        if (categories.isNotEmpty)
          AppSelectionAction(
            icon: Icons.label_outline,
            label: t.librarySelectionMoveToCategory,
            onPressed: () => _pickCategory(context, ref, t),
          ),
      ],
    );
  }

  Future<void> _pickCategory(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations t,
  ) async {
    final svc = ref.read(categoryServiceProvider);
    final categoryId = await showAppChoiceSheet<int>(
      context: context,
      title: t.librarySelectionMoveToCategory,
      choices: [
        for (final c in categories) AppSheetChoice(value: c.id, label: c.name),
      ],
    );
    if (categoryId == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await svc.assign(
        novelIds: Set<int>.from(selectedIds),
        categoryId: categoryId,
      );
    } catch (e) {
      // Keep the selection so another try is one tap away.
      log.w('[library] move to category failed: $e');
      messenger.showErrorToast(t.libraryMoveToCategoryFailed);
      return;
    }
    if (context.mounted) onExit();
  }
}

class _LibraryEmptyState extends StatelessWidget {
  const _LibraryEmptyState();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              AppIcons.libraryOutlined,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.libraryEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.libraryEmptySubtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: Icon(AppIcons.browseOutlined),
              label: Text(t.libraryBrowseSources),
              onPressed: () => GoRouter.of(context).go('/browse'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryNoResults extends StatelessWidget {
  const _LibraryNoResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Text(
          query.isEmpty
              ? t.libraryFilterNoResults
              : t.librarySearchNoResults(query),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
