// AsyncNotifier for Novel Details — Phase 4.3.
//
// Flow per build/refresh:
//   1. Read the `novels` row from DB by id (always exists — Source Detail
//      pre-created it via `NovelLookupService.findOrCreate`).
//   2. Call `PluginService.getNovelDetails(sourceId, url)`.
//   3. Persist returned metadata back to `novels` (author, description,
//      status, genres, cover URL). Chapters are upserted into `chapters`
//      by `(novelId, url)` so existing read/bookmark/scroll-position
//      flags are preserved (Drift Companion semantics — unset columns
//      stay untouched on update).
//   4. Re-read the now-fresh novel row + chapter list and emit.
//
// Error UX (per memory/feedback_error_ux.md — cache-aware degradation):
//   - First load fails → `AsyncError` with no cached data → screen
//     renders the inline `ErrorState`.
//   - Refresh fails when prior data exists → `AsyncError.copyWithPrevious`
//     preserves the last good state in `valueOrNull` → screen keeps
//     showing it + fires a snackbar with Retry.
//
// `inLibrary` toggle is intentionally NOT routed through this notifier
// — it has its own one-shot method (`setInLibrary`) that writes the
// flag and re-reads the row, so toggling never re-fetches from the
// plugin or rewrites chapters.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/covers/cover_storage_service.dart';
import '../../../core/database/chapter_repository.dart';
import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';

/// Aggregate state — the novel row plus its chapters (sorted by
/// `sourceOrder`). Records give value equality so Riverpod doesn't
/// rebuild consumers when the references are the same.
typedef NovelDetailsState = ({NovelEntity novel, List<ChapterEntity> chapters});

class NovelDetailsNotifier extends FamilyAsyncNotifier<NovelDetailsState, int> {
  AppDatabase get _db => ref.read(databaseProvider);

  // Set when the provider auto-disposes (route popped). Riverpod 2.6
  // doesn't expose `ref.mounted` on this notifier ref, so we track it
  // ourselves and bail before any post-`await` `state =` (which would
  // otherwise throw on a disposed notifier). Safe because this notifier
  // has no watched deps — it never recomputes, so onDispose firing means
  // a real disposal.
  bool _disposed = false;

  /// In-flight guard for [refresh]. The snackbar's Retry action, the
  /// AppBar refresh icon, and pull-to-refresh can all fire `refresh()`
  /// — without this they'd race two `_fetchAndPersist` round-trips plus
  /// two parallel `upsertChapters` transactions whose results clobber
  /// each other. The AppBar icon is already gated via
  /// `asyncState.isLoading`, but the other two entry points aren't, so
  /// the guard belongs in the notifier.
  bool _refreshing = false;

  @override
  Future<NovelDetailsState> build(int novelId) async {
    ref.onDispose(() => _disposed = true);
    final novel = await _readNovel(novelId);
    final chapters = await _readChapters(novelId);
    // Cache-first (Mihon-style): on open, show the stored novel + chapters
    // immediately and DON'T contact the source. We hit the source only on
    // the FIRST-ever open (nothing cached yet — never fetched AND no
    // chapters); after that it's queried only on an explicit
    // pull-to-refresh ([refresh]) or a library-wide Updates sweep. Opening
    // a library novel is therefore instant + works offline.
    final everFetched = novel.lastUpdateCheck != null || chapters.isNotEmpty;
    if (everFetched) {
      return (novel: novel, chapters: chapters);
    }
    return _fetchAndPersist(novel);
  }

  /// Fetches details from the source, persists them, and returns the
  /// freshly-read state. The ONLY path that touches the network — used by
  /// the first-open branch in [build] and by [refresh] (which always
  /// re-fetches regardless of cache).
  Future<NovelDetailsState> _fetchAndPersist(NovelEntity novel) async {
    final service = await ref.read(pluginServiceProvider.future);
    final details = await service.getNovelDetails(novel.sourceId, novel.url);
    await _persist(novel, details);
    final refreshed = await _readNovel(novel.id);
    final chapters = await _readChapters(novel.id);
    return (novel: refreshed, chapters: chapters);
  }

  /// Pull-to-refresh / retry. Always re-fetches from the source (the
  /// cache-first [build] does not), preserving the previous state through
  /// the loading transition.
  ///
  /// Guarded by [_refreshing] — a second call while one is in flight is
  /// a no-op (avoiding the race described on the field).
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    state = const AsyncLoading<NovelDetailsState>().copyWithPrevious(state);
    try {
      final novel = await _readNovel(arg);
      final s = await _fetchAndPersist(novel);
      if (_disposed) return;
      state = AsyncData<NovelDetailsState>(s);
    } catch (e, st) {
      if (_disposed) return;
      state = AsyncError<NovelDetailsState>(e, st).copyWithPrevious(state);
    } finally {
      _refreshing = false;
    }
  }

  /// Toggle "Add to library" — writes the flag, re-reads the row, emits
  /// a new state preserving the chapter list. Never triggers a plugin
  /// call.
  Future<void> setInLibrary(bool inLibrary) async {
    final current = state.valueOrNull;
    if (current == null) return;
    await (_db.update(
      _db.novels,
    )..where((t) => t.id.equals(current.novel.id))).write(
      NovelsCompanion(
        inLibrary: Value(inLibrary),
        // Stamp the add time so the Updates feed only counts chapters
        // fetched AFTER this. On remove we leave the old value (a
        // re-add re-stamps it, so the feed restarts from the re-add).
        dateAddedToLibrary: inLibrary
            ? Value(DateTime.now())
            : const Value.absent(),
      ),
    );
    final refreshed = await _readNovel(current.novel.id);
    // Persist / drop the locally-saved cover with library membership
    // (fire-and-forget — cover IO never blocks or fails the toggle).
    if (inLibrary) {
      final url = refreshed.coverUrl;
      if (url != null && url.isNotEmpty) {
        unawaited(
          _withCoverService(
            (covers) => covers.saveCover(
              novelId: refreshed.id,
              coverUrl: url,
              sourceId: refreshed.sourceId,
            ),
          ),
        );
      }
    } else {
      unawaited(
        _withCoverService((covers) => covers.removeCover(refreshed.id)),
      );
    }
    if (_disposed) return;
    state = AsyncData<NovelDetailsState>((
      novel: refreshed,
      chapters: current.chapters,
    ));
  }

  /// Resolves the cover service and runs [body] — best-effort, since
  /// the provider can be in error state (e.g. widget tests with no
  /// path_provider). Cover persistence must never break library flows.
  Future<void> _withCoverService(
    Future<void> Function(CoverStorageService covers) body,
  ) async {
    try {
      final covers = await ref.read(coverStorageProvider.future);
      await body(covers);
    } catch (_) {
      // Cover persistence unavailable — UI falls back to network image.
    }
  }

  /// Persists the per-novel chapter Filter/Sort/Display prefs — a compact
  /// encoded string produced by `ChapterPrefs.encode()` — onto the novel
  /// row so reopening restores the chosen view. Also updates the cached
  /// novel so a within-session reopen seeds from the fresh value.
  Future<void> setChapterPrefs(String encoded) async {
    final current = state.valueOrNull;
    if (current == null) return;
    await (_db.update(_db.novels)..where((t) => t.id.equals(current.novel.id)))
        .write(NovelsCompanion(chapterPrefs: Value(encoded)));
    if (_disposed) return;
    state = AsyncData<NovelDetailsState>((
      novel: current.novel.copyWith(chapterPrefs: Value(encoded)),
      chapters: current.chapters,
    ));
  }

  /// Bulk-flip `chapters.isRead` across a set of chapter ids. Stamps
  /// `lastReadAt` to now when transitioning to read=true; clears it on
  /// read=false. Doesn't insert a `history_entries` row — manual
  /// marking from the chapter list isn't the same UX signal as
  /// actually opening a chapter via the Reader. Re-reads the chapter
  /// list afterwards so the UI reflects the change.
  Future<void> setChaptersRead(Iterable<int> chapterIds, bool isRead) async {
    final current = state.valueOrNull;
    if (current == null || chapterIds.isEmpty) return;
    final ids = chapterIds.toList(growable: false);
    await _db.transaction(() async {
      await (_db.update(_db.chapters)..where((t) => t.id.isIn(ids))).write(
        ChaptersCompanion(
          isRead: Value(isRead),
          lastReadAt: isRead ? Value(DateTime.now()) : const Value(null),
          // Marking UNREAD also wipes reading progress — the partial
          // progress bar clears and a re-read starts from the top.
          // Marking read leaves scrollPosition untouched (absent).
          scrollPosition: isRead ? const Value.absent() : const Value(0),
        ),
      );
      // The reader resumes from the paragraph saved here before the
      // fraction, so "from the top" has to clear it too.
      if (!isRead) {
        await (_db.delete(
          _db.readingPositions,
        )..where((t) => t.chapterId.isIn(ids))).go();
      }
    });
    final chapters = await _readChapters(current.novel.id);
    if (_disposed) return;
    state = AsyncData<NovelDetailsState>((
      novel: current.novel,
      chapters: chapters,
    ));
  }

  /// Single-chapter shortcut around [setChaptersRead]. Convenience for
  /// callers that already have a scalar id (tests, single-row UIs).
  Future<void> setChapterRead(int chapterId, bool isRead) =>
      setChaptersRead({chapterId}, isRead);

  /// Bulk-flip `chapters.isBookmarked` across a set of chapter ids.
  Future<void> setChaptersBookmark(
    Iterable<int> chapterIds,
    bool isBookmarked,
  ) async {
    final current = state.valueOrNull;
    if (current == null || chapterIds.isEmpty) return;
    final ids = chapterIds.toList(growable: false);
    await (_db.update(_db.chapters)..where((t) => t.id.isIn(ids))).write(
      ChaptersCompanion(isBookmarked: Value(isBookmarked)),
    );
    final chapters = await _readChapters(current.novel.id);
    if (_disposed) return;
    state = AsyncData<NovelDetailsState>((
      novel: current.novel,
      chapters: chapters,
    ));
  }

  /// Single-chapter shortcut around [setChaptersBookmark].
  Future<void> setChapterBookmark(int chapterId, bool isBookmarked) =>
      setChaptersBookmark({chapterId}, isBookmarked);

  /// Marks every chapter ordered before [chapterId] as read. Useful
  /// when a reader skips ahead and wants to clear the backlog. No-op
  /// when [chapterId] is the first chapter (no predecessors).
  ///
  /// Operates by `sourceOrder` — the natural ordering the source
  /// returns chapters in — so the menu works the same regardless of
  /// how the user sorts the list visually.
  Future<void> markPreviousChaptersRead(int chapterId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final pivot = current.chapters.firstWhere(
      (c) => c.id == chapterId,
      orElse: () => current.chapters.first,
    );
    final pivotOrder = pivot.sourceOrder;
    // sourceOrder is 0-based and non-negative; index 0 has no predecessors.
    if (pivotOrder == null || pivotOrder == 0) return;
    final now = DateTime.now();
    await (_db.update(_db.chapters)..where(
          (t) =>
              t.novelId.equals(current.novel.id) &
              t.sourceOrder.isSmallerThanValue(pivotOrder) &
              t.isRead.equals(false),
        ))
        .write(
          ChaptersCompanion(isRead: const Value(true), lastReadAt: Value(now)),
        );
    final chapters = await _readChapters(current.novel.id);
    if (_disposed) return;
    state = AsyncData<NovelDetailsState>((
      novel: current.novel,
      chapters: chapters,
    ));
  }

  // ─── Internal helpers ───────────────────────────────────────────────

  Future<NovelEntity> _readNovel(int novelId) {
    return (_db.select(_db.novels)
          ..where((t) => t.id.equals(novelId))
          ..limit(1))
        .getSingle();
  }

  Future<List<ChapterEntity>> _readChapters(int novelId) {
    return (_db.select(_db.chapters)
          ..where((t) => t.novelId.equals(novelId))
          ..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)]))
        .get();
  }

  Future<void> _persist(NovelEntity novel, Map<String, dynamic> details) async {
    // Update the novel row with full metadata. coverUrl can change
    // between the source listing (thumbnail) and the detail page
    // (full-size cover) — prefer the detail-page version when present.
    final author = details['author'] as String?;
    final artist = details['artist'] as String?;
    final description = details['description'] as String?;
    final status = details['status'] as String?;
    final coverUrl = (details['coverUrl'] as String?)?.isNotEmpty == true
        ? details['coverUrl'] as String
        : novel.coverUrl;
    final genresList = (details['genres'] as List?)?.cast<String>() ?? const [];

    // Inherit `language` from the source plugin's `language` column so
    // textDirectionForLanguage(...) can flip the Reader to RTL for
    // Arabic/Hebrew/Farsi/Urdu sources. Plugins can also override
    // explicitly via `details['language']` per-novel if needed.
    final detailsLang = details['language'] as String?;
    String? language = detailsLang ?? novel.language;
    if (language == null || language.isEmpty) {
      final pluginRow =
          await (_db.select(_db.plugins)
                ..where((t) => t.id.equals(novel.sourceId))
                ..limit(1))
              .getSingleOrNull();
      language = pluginRow?.language;
    }

    await (_db.update(_db.novels)..where((t) => t.id.equals(novel.id))).write(
      NovelsCompanion(
        author: Value(author),
        artist: Value(artist),
        description: Value(description),
        status: Value(status),
        coverUrl: Value(coverUrl),
        genres: Value(jsonEncode(genresList)),
        language: Value(language),
        lastUpdateCheck: Value(DateTime.now()),
      ),
    );

    // Keep the locally-saved cover in sync for library novels —
    // overwrite when the URL changed (listing thumbnail → full detail
    // cover, source swapped art), and self-heal a missing file when it
    // didn't (saveCover without overwrite no-ops on an existing file).
    // Fire-and-forget.
    if (novel.inLibrary && coverUrl != null && coverUrl.isNotEmpty) {
      unawaited(
        _withCoverService(
          (covers) => covers.saveCover(
            novelId: novel.id,
            coverUrl: coverUrl,
            sourceId: novel.sourceId,
            overwrite: coverUrl != novel.coverUrl,
          ),
        ),
      );
    }

    // Upsert chapters by `(novelId, url)` (preserving user reading
    // state) + prune vanished untouched chapters. Shared with
    // LibraryRefreshService — see chapter_repository.dart.
    final chapters =
        (details['chapters'] as List?)?.cast<Map<String, dynamic>>() ??
        const [];
    await upsertChapters(_db, novel.id, chapters, novelTitle: novel.title);
  }
}

/// NOT autoDispose — the fetched novel details (a network round-trip via
/// the plugin) are cached in memory across navigation, so returning to a
/// novel is instant instead of re-fetching every time (Tachiyomi/LNReader
/// behaviour). The leaking part — the live chapter Drift subscription —
/// is split into the autoDispose [novelChaptersProvider] below, so we get
/// caching here without keeping a per-novel DB stream open forever.
final novelDetailsProvider =
    AsyncNotifierProvider.family<NovelDetailsNotifier, NovelDetailsState, int>(
      NovelDetailsNotifier.new,
    );

/// Live chapter list for a novel — a Drift **stream**, so read /
/// bookmark / scroll-position changes made anywhere (notably the
/// Reader marking a chapter read at 95 % scroll) reflect on the Novel
/// Details list immediately, with NO manual refresh.
///
/// The [NovelDetailsNotifier] still owns the header + the plugin
/// fetch/persist; this provider just mirrors the `chapters` table so
/// the list stays in sync with reading state. Ordered by `sourceOrder`
/// to match the notifier's one-shot read.
/// autoDispose so the underlying Drift `watch()` subscription is CLOSED
/// when the screen is gone — without it, every visited novel leaks an
/// open per-novel stream subscription that re-runs on every chapters
/// write for the rest of the session.
final novelChaptersProvider = StreamProvider.autoDispose
    .family<List<ChapterEntity>, int>((ref, novelId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.chapters)
            ..where((t) => t.novelId.equals(novelId))
            ..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)]))
          .watch();
    });

/// Live `inLibrary` flag for a novel — a Drift **stream**, so the Novel
/// Details header reflects add/remove made ANYWHERE (notably the Library
/// multi-select "Remove") without the non-autoDispose [novelDetailsProvider]
/// cache going stale. The header reads this for the toggle's *display* state;
/// the toggle ACTION still writes through the notifier's [setInLibrary].
/// autoDispose so the per-novel subscription closes when the screen is gone.
final novelInLibraryProvider = StreamProvider.autoDispose.family<bool, int>((
  ref,
  novelId,
) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.novels)
        ..where((t) => t.id.equals(novelId))
        ..limit(1))
      .watchSingleOrNull()
      .map((n) => n?.inLibrary ?? false);
});
