// Per-chapter download queue (v1).
//
// Persists state to the `downloads` Drift table (schema column `status`
// stores [DownloadStatus.key]) and writes the chapter as READABLE TEXT
// through a [ChapterStore] — into the folder the user chose, under
// `chapters/<source>/<novel>/0001 - Title.txt`. See `chapter_store.dart`
// for why it is prose under a human name rather than the raw plugin
// envelope named by a database id.
//
// Worker loop — serial per source, parallel across sources:
//   1. `enqueue(chapterId)` upserts the row to `queued`, then calls
//      [_kick] which starts the scheduler if it's idle.
//   2. The scheduler finds every source with queued work and drains up
//      to `parallelSourceLimit` of them CONCURRENTLY. Within one source
//      the rows are processed one at a time — that is the part sites
//      care about, and it also mirrors the plugin worker, which
//      serializes calls per runtime anyway.
//   3. Each row flips `queued` → `downloading`, invokes the plugin,
//      writes the file, flips to `done`. Three attempts are made with a
//      2s/4s backoff before the row flips to `failed` with the
//      exception message captured in `error`.
//   4. Repeats until no more queued rows remain.
//
// Beyond those three automatic attempts, retry / cancel are explicit
// user actions. UI affordances live on chapter rows in Novel Details.
//
// The store is injected behind a factory so tests can hand in a
// `LocalChapterStore` over a temp directory.

import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:dio/dio.dart';

import '../../../core/database/database.dart';
import '../../../core/network/guarded_fetch.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/utils/logger.dart';
import '../../../core/plugins/plugin_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/chapter_body.dart';
import '../../reader/data/reader_notifier.dart';
import '../../local_source/data/local_library_service.dart';
import 'chapter_store.dart';
import 'storage_location_service.dart';

/// Persisted enum-as-string for `downloads.status`.
///
///   - `queued`      — waiting for the worker to pick it up.
///   - `downloading` — actively being fetched (one at a time per v1).
///   - `done`        — file written; row's `localPath` points at it.
///   - `failed`      — last attempt threw; `error` has the message.
///   - `cancelled`   — user-cancelled; file deleted if it existed.
enum DownloadStatus {
  queued,
  downloading,
  done,
  failed,
  cancelled;

  static DownloadStatus fromKey(String? raw) {
    return switch (raw) {
      'queued' => DownloadStatus.queued,
      'downloading' => DownloadStatus.downloading,
      'done' => DownloadStatus.done,
      'failed' => DownloadStatus.failed,
      'cancelled' => DownloadStatus.cancelled,
      _ => DownloadStatus.queued,
    };
  }

  String get key => name;
}

/// Resolves the active [ChapterStore]. Injected so tests can hand in a
/// `LocalChapterStore` over a temp directory instead of touching the
/// user's real location.
typedef ChapterStoreProvider = Future<ChapterStore> Function();

/// Synchronously fetches a previously-loaded chapter body for
/// [chapterId] from in-memory state if present, or returns `null` to
/// signal "not cached; fetch over the network." Wired in
/// [downloadServiceProvider] to the reader notifier's cached state via
/// `Ref.exists` + `Ref.read`, so the lookup never triggers a fresh
/// reader build just to probe the cache.
typedef ChapterBodyCacheLookup = Map<String, dynamic>? Function(int chapterId);

/// Drops any in-memory chapter body for [chapterId] (e.g. the reader's
/// cached `ReaderState`) so the next open re-fetches. Wired in
/// [downloadServiceProvider] to `Ref.invalidate(readerProvider(id))`.
typedef ChapterCacheInvalidator = void Function(int chapterId);

/// What a reindex changed: files adopted, and rows dropped because
/// their file was gone.
typedef ReindexResult = ({
  int attached,
  int removed,
  int duplicatesDeleted,
  int novelsImported,
});

/// Last path/URI segment, decoded enough to read a file name out of a
/// `content://` URI or a filesystem path.
String _lastPathSegment(String locator) {
  final decoded = Uri.decodeFull(locator);
  final cut = decoded.lastIndexOf(RegExp(r'[/\:]'));
  return cut < 0 ? decoded : decoded.substring(cut + 1);
}

/// How long to wait before re-attempting a failed fetch, given the
/// zero-based attempt that just failed. Injected so tests can collapse
/// the wait to zero instead of really sleeping through the schedule.
typedef RetryBackoff = Duration Function(int attempt);

/// 2s, 4s, 8s ... — Mihon's `(2 shl attempt).seconds`.
Duration defaultRetryBackoff(int attempt) =>
    Duration(seconds: 2 << attempt.clamp(0, 4));

/// Fetches the bytes of one chapter image.
///
/// Injected rather than reaching for a Dio directly so a download can be
/// tested without a network, and so the guarded fetch stays in one place
/// — an image `src` comes out of scraped chapter HTML and is exactly as
/// untrusted as a cover URL.
typedef ImageBytesFetcher = Future<List<int>?> Function(String url);

/// Resolves the plugin engine, on demand.
///
/// A FUNCTION and not a `PluginService`, because constructing one spins
/// up the QuickJS worker isolate. This service needs it in exactly one
/// place — fetching a chapter's text — while removing a download, reading
/// a status or cancelling need only the database and the file store.
/// Taking the engine as a constructor argument made every one of those
/// wait for JavaScript to boot: the first tap on "Remove download" after
/// launch froze the UI for seconds before deleting a single file.
typedef PluginServiceResolver = Future<PluginService> Function();

class DownloadService {
  DownloadService({
    required AppDatabase db,
    required PluginServiceResolver plugins,
    required ChapterStoreProvider storeProvider,
    ChapterBodyCacheLookup? cachedChapterBody,
    ChapterCacheInvalidator? invalidateChapterCache,
    RetryBackoff? retryBackoff,
    NotificationService notifications = const NoopNotificationService(),
    AppSettingsService? settings,
    ImageBytesFetcher? fetchImageBytes,
  }) : _db = db,
       _plugins = plugins,
       _storeProvider = storeProvider,
       _cachedChapterBody = cachedChapterBody,
       _invalidateChapterCache = invalidateChapterCache,
       _retryBackoff = retryBackoff ?? defaultRetryBackoff,
       _notifications = notifications,
       _settings = settings,
       _fetchImageBytes = fetchImageBytes {
    // Resume the queue on construction. `queued` rows persist across app
    // restarts, but nothing used to re-start the worker loop for them — so
    // anything still queued when the app was killed sat there forever,
    // showing a Cancel button and never progressing. `_kick` is idempotent
    // (guarded by `_workerRunning`) and `_process` CLAIMS each row with a
    // conditional update, so this can't double-fetch.
    unawaited(_kick());
  }

  final AppDatabase _db;

  /// Null when images should not be saved at all — no fetcher, no
  /// requests, and the chapter still downloads.
  final ImageBytesFetcher? _fetchImageBytes;
  final PluginServiceResolver _plugins;
  final ChapterStoreProvider _storeProvider;
  final NotificationService _notifications;

  /// Null in the tests that predate notifications; the gate then reads
  /// as "not enabled", which is the safe direction.
  final AppSettingsService? _settings;

  /// Outcomes of the CURRENT drain, reset when one starts. A field
  /// rather than a return value because the tally spans `_process`
  /// calls across several concurrent per-source futures.
  int _runCompleted = 0;
  int _runFailed = 0;

  /// Returns the chapter body if it's already sitting in memory (e.g.
  /// the user just read it) so a download triggered right after doesn't
  /// re-fetch over the network. Returns `null` when nothing is cached
  /// → fall through to `PluginService.getChapter`.
  final ChapterBodyCacheLookup? _cachedChapterBody;

  /// Called from [remove] (and [cancel] when a file existed) so the
  /// reader's in-memory `ReaderState` is dropped — otherwise a chapter
  /// the user opened while it was still on disk would keep rendering
  /// from the cached state even after the download was removed.
  final ChapterCacheInvalidator? _invalidateChapterCache;

  final RetryBackoff _retryBackoff;

  bool _workerRunning = false;

  // ─── Public API ────────────────────────────────────────────────────

  /// Upserts a `queued` row for [chapterId] and starts the worker if
  /// it's not already running. No-op when the chapter is already
  /// `queued` / `downloading` / `done` — so re-tapping (or `retry` on a
  /// completed download) doesn't redundantly re-fetch. Re-downloading a
  /// completed chapter is done via `remove` then `enqueue`.
  Future<void> enqueue(int chapterId) async {
    final row = await _row(chapterId);
    if (row != null && !_isRequeueable(row.status)) return;
    await _upsertStatus(
      chapterId,
      DownloadStatus.queued,
      queuedAt: DateTime.now(),
      clearError: true,
    );
    unawaited(_kick());
  }

  /// Enqueues every chapter in [chapterIds] in a single transaction.
  /// Used by the Novel Details multi-select Download action. Chapters
  /// already `queued` / `downloading` / `done` are skipped (only absent
  /// or `failed` / `cancelled` rows get (re)queued) so a bulk Download
  /// over a mixed selection never double-fetches in-flight items.
  Future<void> enqueueMany(Iterable<int> chapterIds) async {
    if (chapterIds.isEmpty) return;
    final ids = chapterIds.toList(growable: false);
    final existing = await (_db.select(
      _db.downloads,
    )..where((t) => t.chapterId.isIn(ids))).get();
    final statusById = {for (final r in existing) r.chapterId: r.status};
    final toQueue = ids
        .where((id) => _isRequeueable(statusById[id]))
        .toList(growable: false);
    if (toQueue.isEmpty) return;
    final now = DateTime.now();
    await _db.batch((b) {
      for (final id in toQueue) {
        b.insert(
          _db.downloads,
          DownloadsCompanion.insert(
            chapterId: id,
            status: DownloadStatus.queued.key,
            queuedAt: Value(now),
            error: const Value(null),
          ),
          onConflict: DoUpdate(
            (_) => DownloadsCompanion(
              status: const Value('queued'),
              queuedAt: Value(now),
              error: const Value(null),
            ),
            target: [_db.downloads.chapterId],
          ),
        );
      }
    });
    unawaited(_kick());
  }

  /// A row is (re)queueable only if it's absent, `failed`, or
  /// `cancelled`. `queued` / `downloading` / `done` are left alone.
  static bool _isRequeueable(String? status) {
    final s = DownloadStatus.fromKey(status);
    if (status == null) return true; // no row yet
    return s == DownloadStatus.failed || s == DownloadStatus.cancelled;
  }

  /// Flips the row to `cancelled` and deletes any partial file.
  ///
  /// In-flight cancellation is best-effort on OUTCOME, not on work: the
  /// plugin fetch runs in a worker isolate, so we can't abort the live
  /// network request across that boundary (a CancelToken can't cross
  /// isolates). Instead the worker re-checks the status after the fetch
  /// and its commit is a conditional update — so a cancelled download
  /// never writes a file and never flips to `done`/`failed`, even though
  /// the bytes may already be on the wire. True mid-flight abort is a
  /// future enhancement (thread a CancelToken main→worker→Dio).
  Future<void> cancel(int chapterId) async {
    final row = await _row(chapterId);
    if (row == null) return;
    await _upsertStatus(chapterId, DownloadStatus.cancelled, clearError: true);
    if (row.localPath != null) {
      await (await _storeProvider()).deleteChapter(row.localPath!);
    }
    // Always drop the reader's cached body — the user has expressed
    // intent that this chapter's download should not exist. The reader
    // cache can have been populated EITHER from a previous downloaded
    // file (the obvious case) OR from a recent network read of the same
    // chapter (we don't want to keep serving the in-memory copy after
    // the user cancels). Previously this was gated on `hadFile == true`,
    // which missed the network-read-then-cancel case.
    _invalidateChapterCache?.call(chapterId);
  }

  /// Resets a `failed` (or `cancelled`) row to `queued` and re-kicks
  /// the worker. No-op if the row is already in flight or done.
  Future<void> retry(int chapterId) => enqueue(chapterId);

  /// Deletes the row + on-disk file. Used by the "Remove download"
  /// affordance to free space.
  ///
  /// Always drops the reader's in-memory `ReaderState` via
  /// [_invalidateChapterCache] so a chapter the user is currently
  /// reading (whose body was loaded from the file we're about to
  /// delete, OR from an earlier network read) doesn't keep rendering
  /// from a stale cache. Fires even when no row exists in the table —
  /// the user's intent was "this chapter's saved data should not be
  /// served," and that includes any in-memory body.
  Future<void> remove(int chapterId) async {
    final row = await _row(chapterId);
    if (row != null) {
      // For a LOCAL novel the "download" IS the user's own file, so the
      // row goes but the file stays. (The next local scan re-links it,
      // which is the honest outcome: you cannot un-download a book you
      // put in the folder yourself.)
      if (row.localPath != null && !await _isLocalChapter(chapterId)) {
        await (await _storeProvider()).deleteChapter(row.localPath!);
      }
      await (_db.delete(
        _db.downloads,
      )..where((t) => t.chapterId.equals(chapterId))).go();
    }
    _invalidateChapterCache?.call(chapterId);
  }

  /// Stream of every download row — drives a future Downloads tab /
  /// queue inspector. Currently powers the per-row status icon.
  Stream<List<DownloadEntity>> watchAll() {
    return (_db.select(
      _db.downloads,
    )..orderBy([(t) => OrderingTerm.desc(t.queuedAt)])).watch();
  }

  /// Stream of `chapterId → status` so chapter rows can colour their
  /// download icon without firing per-row queries. Map omits chapters
  /// without a row at all (= "not downloaded, not queued").
  Stream<Map<int, DownloadStatus>> watchStatuses() {
    return watchAll().map((rows) {
      final map = <int, DownloadStatus>{};
      for (final row in rows) {
        map[row.chapterId] = DownloadStatus.fromKey(row.status);
      }
      return map;
    });
  }

  // ─── Worker loop ───────────────────────────────────────────────────

  /// Drains the queue, one download per source but several sources at
  /// once. Idempotent — only one scheduler is active at any moment
  /// thanks to [_workerRunning].
  ///
  /// WHY PER-SOURCE RATHER THAN A FLAT LIMIT
  /// ---------------------------------------
  /// This used to take one `queued` row at a time, globally. Downloading
  /// 40 chapters spread over 4 sources therefore took four times longer
  /// than it needed to — and bought no politeness, because the four
  /// sites were never the bottleneck for each other.
  ///
  /// Mihon's model, adopted here: never two downloads against the SAME
  /// source (that is the part sites care about), but up to
  /// `parallelSourceLimit` sources concurrently. It also happens to
  /// match what the plugin worker already does — it serializes calls per
  /// runtime and runs different plugins in parallel — so a source's
  /// downloads were already going to queue up behind each other inside
  /// the worker regardless.
  Future<void> _kick() async {
    if (_workerRunning) return;
    _workerRunning = true;
    _runCompleted = 0;
    _runFailed = 0;
    int completed = 0;
    int failed = 0;
    try {
      while (true) {
        final sources = await _queuedSourceIds();
        if (sources.isEmpty) break;
        final limit = await _parallelSourceLimit();
        // Each source drains SERIALLY in its own future; the slice of
        // sources runs concurrently. Failures are contained per source
        // (`_process` swallows and marks the row), so one dead site
        // can't abort the others.
        await Future.wait(sources.take(limit).map(_drainSource));
      }
    } finally {
      // INVARIANT: no `await` between the loop deciding there is nothing
      // left and the guard being released. Dart runs this stretch
      // synchronously, so an `enqueue` cannot land in the gap and be
      // told "already running" by a loop that has just exited. Put an
      // await in here and queued rows start going missing with no error
      // and no retry — add a re-check if you ever need one.
      completed = _runCompleted;
      failed = _runFailed;
      _workerRunning = false;
    }
    // Reported OUTSIDE the guard, from the captured tally. Reading the
    // fields here instead would report whatever the NEXT run had
    // counted so far: this awaits, a fresh `_kick` resets them to zero,
    // and the summary silently becomes "0 downloaded".
    await _reportRun(completed, failed);
  }

  /// Progress + a closing summary for one drain.
  ///
  /// Reported at the RUN level, not per chapter: a notification per
  /// finished chapter would post fifty times for a fifty-chapter novel,
  /// which is indistinguishable from spam. One line that updates in
  /// place while it works, one summary when it stops.
  Future<void> _reportRun(int completed, int failed) async {
    // Nothing was actually downloaded — the constructor kicks the worker
    // on every launch, and an empty queue must not announce itself.
    if (completed == 0 && failed == 0) return;
    try {
      await _notifications.cancel(NotificationIds.downloadProgress);
      if (!await _notificationsWanted()) return;
      await _notifications.showDownloadsComplete(
        completed: completed,
        failed: failed,
      );
    } catch (_) {
      // Reporting is the reward, not the work.
    }
  }

  Future<bool> _notificationsWanted() async {
    final settings = _settings;
    if (settings == null) return false;
    return settings.getNotifyDownloads();
  }

  /// Posts the in-place progress line.
  ///
  /// The total is recomputed each time rather than captured at the
  /// start, because a user can queue more chapters mid-run — a bar that
  /// counted to a total fixed at the beginning would sit at "12 of 12"
  /// while still downloading.
  Future<void> _reportProgress(String chapterName) async {
    if (!await _notificationsWanted()) return;
    try {
      final remaining = await _queuedCount();
      final finished = _runCompleted + _runFailed;
      await _notifications.showDownloadProgress(
        chapterName: chapterName,
        current: finished,
        total: finished + remaining,
      );
    } catch (_) {}
  }

  Future<int> _queuedCount() async {
    final count = _db.downloads.chapterId.count();
    final query = _db.selectOnly(_db.downloads)
      ..addColumns([count])
      ..where(_db.downloads.status.equals(DownloadStatus.queued.key));
    final row = await query.getSingleOrNull();
    return row?.read(count) ?? 0;
  }

  /// Distinct source ids that currently have at least one `queued` row,
  /// oldest queue time first so the ordering the user created is kept.
  Future<List<String>> _queuedSourceIds() async {
    final rows =
        await (_db.select(_db.downloads).join([
                innerJoin(
                  _db.chapters,
                  _db.chapters.id.equalsExp(_db.downloads.chapterId),
                ),
                innerJoin(
                  _db.novels,
                  _db.novels.id.equalsExp(_db.chapters.novelId),
                ),
              ])
              ..where(_db.downloads.status.equals(DownloadStatus.queued.key))
              ..orderBy([OrderingTerm.asc(_db.downloads.queuedAt)]))
            .get();
    final seen = <String>{};
    for (final r in rows) {
      seen.add(r.readTable(_db.novels).sourceId);
    }
    return seen.toList(growable: false);
  }

  /// Processes every queued row for one source, one after another.
  Future<void> _drainSource(String sourceId) async {
    while (true) {
      final next = await _nextQueuedFor(sourceId);
      if (next == null) return;
      await _process(next);
    }
  }

  Future<DownloadEntity?> _nextQueuedFor(String sourceId) async {
    final row =
        await (_db.select(_db.downloads).join([
                innerJoin(
                  _db.chapters,
                  _db.chapters.id.equalsExp(_db.downloads.chapterId),
                ),
                innerJoin(
                  _db.novels,
                  _db.novels.id.equalsExp(_db.chapters.novelId),
                ),
              ])
              ..where(
                _db.downloads.status.equals(DownloadStatus.queued.key) &
                    _db.novels.sourceId.equals(sourceId),
              )
              ..orderBy([OrderingTerm.asc(_db.downloads.queuedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row?.readTable(_db.downloads);
  }

  Future<int> _parallelSourceLimit() async {
    try {
      return await AppSettingsService(_db).getParallelSourceLimit();
    } catch (_) {
      // A settings read must never be able to stall the queue.
      return 3;
    }
  }

  Future<void> _process(DownloadEntity row) async {
    // Atomically CLAIM the row: flip queued→downloading only if it's
    // still queued. If 0 rows change, another worker loop (e.g. after a
    // service rebuild) already took it — skip to avoid double-fetching
    // the same chapter.
    final claimed =
        await (_db.update(_db.downloads)..where(
              (t) =>
                  t.chapterId.equals(row.chapterId) &
                  t.status.equals(DownloadStatus.queued.key),
            ))
            .write(const DownloadsCompanion(status: Value('downloading')));
    if (claimed == 0) return;
    try {
      final chapter = await (_db.select(
        _db.chapters,
      )..where((t) => t.id.equals(row.chapterId))).getSingleOrNull();
      if (chapter == null) {
        await _markFailed(row.chapterId, 'Chapter not found');
        return;
      }
      final novel = await (_db.select(
        _db.novels,
      )..where((t) => t.id.equals(chapter.novelId))).getSingleOrNull();
      if (novel == null) {
        await _markFailed(row.chapterId, 'Novel not found');
        return;
      }

      // User may have cancelled while we were awaiting DB reads.
      final live = await _row(row.chapterId);
      if (live == null || live.status == DownloadStatus.cancelled.key) return;

      // Reuse the reader's in-memory body if the user just read this
      // chapter — saves a network round-trip (which is the whole point
      // of having it cached). When nothing is cached the lookup returns
      // null and we fall back to the normal plugin fetch path.
      final cached = _cachedChapterBody?.call(row.chapterId);
      final body =
          cached ??
          await _fetchWithRetry(row.chapterId, novel.sourceId, chapter.url);
      // Null means the user cancelled during a backoff wait.
      if (body == null) return;

      // Re-check cancellation after the (slow) fetch.
      final stillLive = await _row(row.chapterId);
      if (stillLive == null ||
          stillLive.status == DownloadStatus.cancelled.key) {
        return;
      }

      // Store READABLE PROSE under a human name, not the raw plugin
      // envelope under a database id. Three reasons: the user can open and
      // read the file, it lives in a folder they chose, and the per-novel
      // `index.json` lets a rescan re-attach these files after a reinstall
      // (the old `<chapterId>.txt` name was a local autoincrement id, so
      // the app could not recognise its own files). Round-trips through
      // the same normalizer the reader uses, so what you export is exactly
      // what you read.
      final store = await _storeProvider();
      if (!store.isReady) {
        throw StateError('No storage folder chosen for downloads');
      }
      // Images BEFORE the chapter file, so a chapter is never marked
      // done while the pictures it refers to are still missing. A failure
      // here is not fatal — see `_saveChapterImages`.
      await _saveChapterImages(
        store: store,
        novel: novel,
        chapterUrl: chapter.url,
        body: body,
      );
      final text = paragraphsFromChapterBody(body).join('\n\n');
      final locator = await store.writeChapter(
        ChapterRef(
          sourceId: novel.sourceId,
          novelUrl: novel.url,
          novelTitle: novel.title,
          chapterUrl: chapter.url,
          chapterName: chapter.name,
          order: chapter.sourceOrder ?? row.chapterId,
        ),
        text,
      );
      if (locator == null) throw StateError('Could not write the chapter file');

      // Commit `done` with a CONDITIONAL update — only if the row is
      // still `downloading`. If the user cancelled in the gap (status
      // already `cancelled`), 0 rows change and we delete the file we
      // just wrote rather than leaving it orphaned + reviving the cancel.
      final updated =
          await (_db.update(_db.downloads)..where(
                (t) =>
                    t.chapterId.equals(row.chapterId) &
                    t.status.equals(DownloadStatus.downloading.key),
              ))
              .write(
                DownloadsCompanion(
                  status: const Value('done'),
                  localPath: Value(locator),
                  completedAt: Value(DateTime.now()),
                  attempts: Value(row.attempts + 1),
                  error: const Value(null),
                ),
              );
      if (updated == 0) {
        await store.deleteChapter(locator);
      } else {
        // Counted here, not before the write: an update that changed 0
        // rows means the user cancelled in the gap, and a cancellation
        // is not a completed download.
        _runCompleted++;
        await _reportProgress(chapter.name);
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Download failed for chapter ${row.chapterId}: $e\n$st');
      }
      await _markFailed(row.chapterId, e.toString());
    }
  }

  /// Moves a migrated novel's downloaded files into the folder that now
  /// matches its database rows.
  ///
  /// Migration re-keys the rows inside a transaction; it deliberately
  /// does not touch the disk, because file I/O inside a write
  /// transaction is a good way to hold a lock across a slow SAF call.
  /// That leaves the files under the OLD novel's folder, which the
  /// reindex has to be defended against (see the locator check in its
  /// prune pass) and which means the old folder can never be cleaned up
  /// without breaking the new novel's downloads.
  ///
  /// This closes that gap properly: afterwards the layout on disk
  /// matches the database again, and the old folder holds nothing that
  /// anything still points at.
  ///
  /// BEST EFFORT, and called OUTSIDE the migration transaction. A move
  /// that fails leaves the row pointing at a file that still exists
  /// exactly where it was, which is the state the reindex already
  /// tolerates — so a failure here costs tidiness, never a download.
  ///
  /// Returns how many files were moved.
  Future<int> relocateAfterMigration({
    required int newNovelId,
    required String oldNovelUrl,
  }) async {
    final oldKey = shortKey(oldNovelUrl);
    var moved = 0;
    try {
      final store = await _storeProvider();
      if (!store.isReady) return 0;

      final novel =
          await (_db.select(_db.novels)
                ..where((t) => t.id.equals(newNovelId))
                ..limit(1))
              .getSingleOrNull();
      if (novel == null) return 0;

      final rows =
          await (_db.select(_db.downloads).join([
                innerJoin(
                  _db.chapters,
                  _db.chapters.id.equalsExp(_db.downloads.chapterId),
                ),
              ])..where(
                _db.chapters.novelId.equals(newNovelId) &
                    _db.downloads.status.equals(DownloadStatus.done.key),
              ))
              .get();

      for (final row in rows) {
        final download = row.readTable(_db.downloads);
        final chapter = row.readTable(_db.chapters);
        final path = download.localPath;
        if (path == null) continue;
        // Only files still filed under the OLD novel. The target novel
        // may already have had downloads of its own, and rewriting
        // those would be pure churn.
        if (!path.contains(oldKey)) continue;

        final text = await store.readChapter(path);
        // Unreadable means the file is already gone or the grant was
        // revoked. Leaving the row alone is right either way — the
        // reader's own self-heal handles a missing file.
        if (text == null) continue;

        final locator = await store.writeChapter(
          ChapterRef(
            sourceId: novel.sourceId,
            novelUrl: novel.url,
            novelTitle: novel.title,
            chapterUrl: chapter.url,
            chapterName: chapter.name,
            order: chapter.sourceOrder ?? chapter.id,
          ),
          text,
        );
        if (locator == null) continue;

        // Point the row at the new file BEFORE deleting the old one. If
        // the process dies between these two, the row is valid and one
        // stale file is left behind — the reverse order would leave the
        // row pointing at a file that no longer exists.
        await (_db.update(_db.downloads)
              ..where((t) => t.id.equals(download.id)))
            .write(DownloadsCompanion(localPath: Value(locator)));
        if (locator != path) await store.deleteChapter(path);
        moved++;
      }
    } catch (e) {
      log.w('[downloads] could not relocate after migration: $e');
    }
    return moved;
  }

  // ─── Auto-delete after reading ─────────────────────────────────────

  /// Deletes downloads for chapters the user has finished, keeping a
  /// sliding window of the most recent ones.
  ///
  /// This is what makes unlimited downloading safe — without it a
  /// completionist's library grows forever. But it DELETES FILES THE
  /// USER ASKED FOR, so it is deliberately hedged:
  ///
  ///   * off by default (`keepReadChapters` is -1)
  ///   * bookmarked chapters are NEVER deleted, whatever the window —
  ///     a bookmark is the user saying "keep this"
  ///   * only chapters BEFORE the current one in reading order are
  ///     considered, so going back a chapter can't delete what you are
  ///     about to re-read
  ///   * only rows in the `done` state are touched; a queued or
  ///     in-flight download is left alone
  ///
  /// Returns how many downloads were removed.
  Future<int> pruneReadDownloads({
    required int novelId,
    required int currentChapterId,
  }) async {
    final keep = await _keepReadChapters();
    if (keep < 0) return 0;

    final siblings =
        await (_db.select(_db.chapters)
              ..where((t) => t.novelId.equals(novelId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.sourceOrder),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    final currentIndex = siblings.indexWhere((c) => c.id == currentChapterId);
    if (currentIndex < 0) return 0;

    // With keep = 0 the chapter just finished is itself eligible; with
    // keep = N the N most recent read chapters up to and including it
    // are spared.
    final lastKeptIndex = currentIndex - keep;
    if (lastKeptIndex < 0) return 0;

    // Never auto-delete a LOCAL novel: those files are the user's only
    // copy, put there by hand. "Free up space" must not mean "delete the
    // books you imported".
    final novel = await (_db.select(
      _db.novels,
    )..where((t) => t.id.equals(novelId))).getSingleOrNull();
    if (novel == null || novel.sourceId == kLocalSourceId) return 0;

    final candidates = <int>[
      for (var i = 0; i <= lastKeptIndex; i++)
        if (siblings[i].isRead && !siblings[i].isBookmarked) siblings[i].id,
    ];
    if (candidates.isEmpty) return 0;

    final rows = await (_db.select(
      _db.downloads,
    )..where((t) => t.chapterId.isIn(candidates))).get();

    var removed = 0;
    for (final row in rows) {
      if (DownloadStatus.fromKey(row.status) != DownloadStatus.done) continue;
      await remove(row.chapterId);
      removed++;
    }
    return removed;
  }

  /// Whether this chapter belongs to a novel imported from the user's
  /// own `local/` folder.
  Future<bool> _isLocalChapter(int chapterId) async {
    final rows = await (_db.select(_db.chapters).join([
      innerJoin(_db.novels, _db.novels.id.equalsExp(_db.chapters.novelId)),
    ])..where(_db.chapters.id.equals(chapterId))).get();
    if (rows.isEmpty) return false;
    return rows.first.readTable(_db.novels).sourceId == kLocalSourceId;
  }

  Future<int> _keepReadChapters() async {
    try {
      return await AppSettingsService(_db).getKeepReadChapters();
    } catch (_) {
      // Unreadable setting must mean "keep everything", never "delete".
      return -1;
    }
  }

  // ─── Fetch with backoff ────────────────────────────────────────────

  /// Total attempts for one download before the row is marked `failed`.
  static const int _maxFetchAttempts = 3;

  /// Fetches the chapter body, retrying a failed attempt after a short
  /// wait.
  ///
  /// Scraped sources fail transiently all the time — a timeout, a 503, a
  /// dropped connection. Before this, a single blip marked the row
  /// `failed` and the user had to notice and tap Retry. Three attempts
  /// at 2s then 4s (Mihon's schedule) turns most of those into
  /// successes the user never sees.
  ///
  /// Deliberately an IN-FLIGHT retry rather than a re-queue: it holds
  /// this source's serial slot for a few extra seconds, but every other
  /// source keeps downloading, and it needs no timer, no extra column,
  /// and no way to leave a row queued-but-never-picked-up.
  ///
  /// Returns null when the user cancelled while we were waiting — the
  /// caller treats that as "stop, quietly".
  Future<Map<String, dynamic>?> _fetchWithRetry(
    int chapterId,
    String sourceId,
    String chapterUrl,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await (await _plugins()).getChapter(sourceId, chapterUrl);
      } catch (e) {
        if (attempt >= _maxFetchAttempts - 1) rethrow;
        if (kDebugMode) {
          debugPrint(
            'Download attempt ${attempt + 1} failed for chapter '
            '$chapterId ($e) — retrying',
          );
        }
        await Future<void>.delayed(_retryBackoff(attempt));
        // Cancelling during the wait must not be undone by the retry.
        final live = await _row(chapterId);
        if (live == null || live.status == DownloadStatus.cancelled.key) {
          return null;
        }
      }
    }
  }

  // ─── Helpers ───────────────────────────────────────────────────────

  Future<DownloadEntity?> _row(int chapterId) {
    return (_db.select(
      _db.downloads,
    )..where((t) => t.chapterId.equals(chapterId))).getSingleOrNull();
  }

  Future<void> _upsertStatus(
    int chapterId,
    DownloadStatus status, {
    DateTime? queuedAt,
    bool clearError = false,
  }) async {
    await _db
        .into(_db.downloads)
        .insert(
          DownloadsCompanion.insert(
            chapterId: chapterId,
            status: status.key,
            queuedAt: Value(queuedAt),
            error: clearError ? const Value(null) : const Value.absent(),
          ),
          onConflict: DoUpdate(
            (_) => DownloadsCompanion(
              status: Value(status.key),
              queuedAt: queuedAt != null
                  ? Value(queuedAt)
                  : const Value.absent(),
              error: clearError ? const Value(null) : const Value.absent(),
            ),
            target: [_db.downloads.chapterId],
          ),
        );
  }

  Future<void> _markFailed(int chapterId, String error) async {
    final row = await _row(chapterId);
    // No row at all means the user REMOVED this download while the fetch
    // was still in flight. The insert below would resurrect it as a
    // `failed` row the user never asked for — a deleted download
    // reappearing in the queue with an error. Nothing to mark; bail.
    if (row == null) return;
    // Don't overwrite a user cancellation (or an already-complete
    // download) with `failed`: when the user cancels mid-flight the
    // in-flight fetch still runs to completion and may throw on the way
    // out — that exception must not revive the row to `failed`.
    if (row.status == DownloadStatus.cancelled.key ||
        row.status == DownloadStatus.done.key) {
      return;
    }
    _runFailed++;
    await _db
        .into(_db.downloads)
        .insert(
          DownloadsCompanion.insert(
            chapterId: chapterId,
            status: DownloadStatus.failed.key,
            error: Value(error),
          ),
          onConflict: DoUpdate(
            (_) => DownloadsCompanion(
              status: const Value('failed'),
              error: Value(error),
              attempts: Value(row.attempts + 1),
            ),
            target: [_db.downloads.chapterId],
          ),
        );
  }

  /// Re-attaches chapter files already sitting in the storage folder to
  /// this device's database.
  ///
  /// This is what makes downloads survive a reinstall. Each novel folder
  /// carries an `index.json` of natural keys (`sourceId` + novel URL +
  /// chapter URL), so a file written on another install — where the local
  /// autoincrement ids were completely different — can still be matched to
  /// the right chapter row here. Only chapters the user actually has in
  /// their library are matched; a file for a novel they never added is
  /// left alone rather than conjuring rows for it.
  ///
  /// Returns how many downloads were newly attached.
  /// Reconciles the download table against what is actually on disk.
  ///
  /// Runs BOTH directions, which is the whole point:
  ///
  ///   * files present but untracked  -> attach (a reinstall, a restored
  ///     backup, or chapters copied in from another device)
  ///   * rows marked `done` whose file is GONE -> drop
  ///
  /// The second half exists because the chapters live in a folder the
  /// user owns and can empty from a file manager at any time. Without
  /// it, a deleted chapter still shows as downloaded, still refuses to
  /// re-download (the queue skips `done` rows), and fails to open
  /// offline. Mihon carries a whole `DownloadCache` for the same reason:
  /// "we don't have any control over the filesystem and the user can
  /// delete the folders at any time without the app noticing."
  ///
  /// Matching is on DERIVED KEYS rather than the stored locator string:
  /// a `content://` URI written by SAF is not guaranteed to be byte-
  /// identical to the one a later directory listing reports, and a
  /// string mismatch here would delete a row whose file is fine.
  ///
  /// Returns null when the folder could not be READ at all — the caller
  /// must not treat that as "everything is gone".
  Future<ReindexResult?> reindexStorage() async {
    final store = await _storeProvider();
    if (!store.isReady) return null;

    final List<DetectedChapter> found;
    try {
      found = await store.scan();
    } catch (e) {
      // A revoked SAF grant or an unreadable folder. Pruning here would
      // erase the user's entire download index over a permission blip.
      if (kDebugMode) debugPrint('Reindex aborted, folder unreadable: $e');
      return null;
    }

    final novels = await _db.select(_db.novels).get();
    final novelById = {for (final n in novels) n.id: n};
    final novelIdByKey = {
      for (final n in novels)
        '${sanitizeFileName(n.sourceId)}|${shortKey(n.url)}': n.id,
    };
    final chapters = await _db.select(_db.chapters).get();
    final chapterById = {for (final c in chapters) c.id: c};
    final chapterIdByKey = {
      for (final c in chapters) '${c.novelId}|${shortKey(c.url)}': c.id,
    };

    final downloads = await _db.select(_db.downloads).get();
    final tracked = {for (final d in downloads) d.chapterId};
    // Locators already claimed by SOME download row.
    //
    // Chapter ids are not enough on their own. Migrating a novel to
    // another source moves its download rows onto the TARGET chapters
    // while the files stay in the old novel's folder — so the old
    // chapters end up untracked with their files still on disk, and the
    // forward pass below would adopt each file a SECOND time. Two rows
    // then point at one file, and deleting either download removes the
    // file out from under the other.
    final trackedPaths = {
      for (final d in downloads)
        if (d.localPath != null) d.localPath!,
    };

    // ── Import: folders whose novel isn't in the database at all ──
    //
    // Without this, "auto-detect downloaded chapters" only works when
    // the rows already exist — after a backup restore, say. Copy a
    // chapters folder over from another phone and the scan FINDS every
    // file and then silently drops it, because there is nothing to
    // attach it to.
    //
    // `index.json` is what closes that gap: it carries the sourceId,
    // novel URL and title, plus every file's chapter URL — exactly
    // enough to rebuild the rows. This is the purpose that earns the
    // manifest its place, since detection itself never reads it.
    //
    // Only folders WE wrote can be imported (nothing else has an
    // index), so this restores our own data rather than inventing
    // library entries out of arbitrary files.
    var imported = 0;
    final unknownFolders = <String, DetectedChapter>{};
    for (final f in found) {
      final key = '${f.sourceDir}|${f.novelKey}';
      if (novelIdByKey.containsKey(key)) continue;
      unknownFolders.putIfAbsent(key, () => f);
    }
    for (final entry in unknownFolders.entries) {
      final raw = await store.readNovelIndex(entry.value.novelDirLocator);
      if (raw == null) continue;
      final index = decodeChapterIndex(raw);
      if (index == null || index.chapters.isEmpty) continue;
      final newNovelId = await _importFromIndex(index);
      if (newNovelId == null) continue;
      // Make the freshly-created rows visible to the passes below.
      novelIdByKey[entry.key] = newNovelId;
      for (final url in index.chapters.values) {
        final id = await _chapterIdFor(newNovelId, url);
        if (id != null) chapterIdByKey['$newNovelId|${shortKey(url)}'] = id;
      }
      imported++;
    }

    // ── Forward: adopt files we aren't tracking ──
    var attached = 0;
    for (final f in found) {
      final novelId = novelIdByKey['${f.sourceDir}|${f.novelKey}'];
      if (novelId == null) continue;
      final chapterId = chapterIdByKey['$novelId|${f.chapterKey}'];
      if (chapterId == null || tracked.contains(chapterId)) continue;
      // A file that some other chapter already owns is not an orphan.
      if (trackedPaths.contains(f.locator)) continue;
      await _db
          .into(_db.downloads)
          .insert(
            DownloadsCompanion.insert(
              chapterId: chapterId,
              status: DownloadStatus.done.key,
              localPath: Value(f.locator),
              completedAt: Value(DateTime.now()),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      attached++;
    }

    // ── Duplicates: one chapter, several files ──
    //
    // Cleanup for the missing-`overwrite` bug: SAF answered "create
    // `X.txt`" when `X.txt` already existed by inventing `X (1).txt`, so
    // every re-download left the previous copy behind. Those extras are
    // provably ours (same derived key, and a name only Android
    // generates), so removing them is safe — and they are pure waste,
    // since nothing can reach them.
    var deduped = 0;
    final byKey = <String, List<DetectedChapter>>{};
    for (final f in found) {
      byKey
          .putIfAbsent('${f.sourceDir}|${f.novelKey}|${f.chapterKey}', () => [])
          .add(f);
    }
    for (final group in byKey.values) {
      if (group.length < 2) continue;
      // Keep the one the DB points at if we can tell, else the first
      // non-duplicate-looking name — never delete the only real file.
      final keep = group.firstWhere(
        (f) => !isSafDuplicateName(_lastPathSegment(f.locator)),
        orElse: () => group.first,
      );
      for (final f in group) {
        if (identical(f, keep)) continue;
        await store.deleteChapter(f.locator);
        deduped++;
      }
    }

    // ── Reverse: drop rows whose file is no longer there ──
    final onDisk = {
      for (final f in found) '${f.sourceDir}|${f.novelKey}|${f.chapterKey}',
    };
    // The locators the scan actually saw.
    //
    // The derived-key check below asks "is there a file filed under this
    // chapter's novel?" — which is the wrong question after a MIGRATION.
    // Migrating moves the download row onto the target novel's chapter
    // while the file stays under the OLD novel's folder, so the row's
    // chapter derives a key that matches nothing and the row was pruned.
    // Every downloaded chapter of a migrated novel therefore
    // disappeared on the next reindex — which runs automatically at
    // startup and on resume, so no user action was needed beyond
    // migrating, and the files were left orphaned on disk.
    //
    // A locator that the scan just saw is positive evidence the file is
    // there. Matching can produce false NEGATIVES (a SAF listing need
    // not return a byte-identical URI), in which case we simply fall
    // through to the key check as before — it cannot produce a false
    // positive, so this is strictly safer than what it replaces.
    final onDiskLocators = {for (final f in found) f.locator};
    final stale = <int>[];
    for (final d in downloads) {
      // ONLY completed rows claim a file. A queued or in-flight one has
      // no file yet by definition, and deleting it would cancel work the
      // user asked for.
      if (DownloadStatus.fromKey(d.status) != DownloadStatus.done) continue;
      final path = d.localPath;
      if (path != null && onDiskLocators.contains(path)) continue;
      final chapter = chapterById[d.chapterId];
      if (chapter == null) continue;
      final novel = novelById[chapter.novelId];
      if (novel == null) continue;
      // LOCAL NOVELS ARE NOT DOWNLOADS. Their files live under `local/`,
      // not `chapters/`, so the scan above never sees them and every one
      // would look like a vanished file — pruning would silently unlink
      // the user's own imported books on the next sweep.
      if (novel.sourceId == kLocalSourceId) continue;
      final key =
          '${sanitizeFileName(novel.sourceId)}|${shortKey(novel.url)}'
          '|${shortKey(chapter.url)}';
      if (!onDisk.contains(key)) stale.add(d.chapterId);
    }

    if (stale.isNotEmpty) {
      await (_db.delete(
        _db.downloads,
      )..where((t) => t.chapterId.isIn(stale))).go();
      // Drop any in-memory body too, or a chapter the user is currently
      // reading keeps rendering from a file that no longer exists.
      for (final id in stale) {
        _invalidateChapterCache?.call(id);
      }
    }

    return (
      attached: attached,
      removed: stale.length,
      duplicatesDeleted: deduped,
      novelsImported: imported,
    );
  }

  /// Runs a reindex if the user's chosen schedule says one is due.
  ///
  /// Called at startup. Deliberately fire-and-forget and completely
  /// silent: it is a background correctness sweep, and neither its
  /// findings nor its failures are worth interrupting the user for. The
  /// manual "Find downloaded chapters" action is the loud version.
  Future<ReindexResult?> reindexIfStale({DateTime? now}) async {
    final at = now ?? DateTime.now();
    try {
      final settings = AppSettingsService(_db);
      final frequency = await settings.getDownloadCheckFrequency();
      final interval = frequency.interval;
      // Null interval = the user turned automatic checking off entirely.
      if (interval == null) return null;
      final last = await settings.getLastReindexAt();
      if (last != null && at.difference(last) < interval) return null;

      final result = await reindexStorage();
      // Only stamp on a REAL run. A null result means the folder could
      // not be read (or none is configured), and stamping would then
      // suppress the next hour of attempts over a transient failure.
      if (result != null) await settings.stampReindexNow(at);
      return result;
    } catch (_) {
      return null;
    }
  }

  /// Saves the pictures a chapter refers to, beside the chapter itself.
  ///
  /// Best-effort by contract. A chapter whose text downloaded but whose
  /// illustration 404'd is still worth having offline, so nothing here
  /// fails the download — the reader falls back to the network, and to a
  /// marker carrying the `alt` when there is no network either.
  ///
  /// Skipped entirely when no fetcher was supplied or the user turned
  /// image downloads off: no fetcher, no requests, no files.
  Future<void> _saveChapterImages({
    required ChapterStore store,
    required NovelEntity novel,
    required String chapterUrl,
    required Map<String, dynamic> body,
  }) async {
    final fetch = _fetchImageBytes;
    if (fetch == null) return;
    final settings = _settings;
    if (settings != null && !await settings.getDownloadChapterImages()) return;

    // De-duplicated: the same illustration can appear twice in a chapter,
    // and the name is content-addressed anyway, so fetching it twice would
    // write identical bytes to the same path.
    final urls = <String>{};
    for (final block in chapterBlocksFromChapterBody(body)) {
      if (block is! ImageBlock) continue;
      final resolved = _absoluteImageUrl(block.url, chapterUrl);
      if (resolved != null) urls.add(resolved);
    }
    if (urls.isEmpty) return;

    // A marker so the gallery does not index a novel's illustrations into
    // the user's photos — the same courtesy the cover and plugin-icon
    // stores already extend.
    await store.writeAuxFile([
      kChaptersDirName,
      sanitizeFileName(novel.sourceId),
      novelFolderName(novel.url, novel.title),
      kChapterImagesDirName,
      '.nomedia',
    ], const <int>[]);

    for (final url in urls) {
      try {
        final bytes = await fetch(url);
        if (bytes == null || bytes.isEmpty) continue;
        await store.writeAuxFile(
          chapterImageSegments(
            sourceId: novel.sourceId,
            novelUrl: novel.url,
            novelTitle: novel.title,
            imageUrl: url,
          ),
          bytes,
        );
      } catch (e) {
        log.w('[downloads] image failed, chapter still saved: $url ($e)');
      }
    }
  }

  /// Resolves a possibly-relative image `src` against the chapter's URL,
  /// or null when it is unusable. Mirrors the reader, which has to make
  /// the same call to find the file this wrote.
  static String? _absoluteImageUrl(String src, String chapterUrl) {
    final raw = src.trim();
    if (raw.isEmpty || raw.startsWith('data:')) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    try {
      return Uri.parse(chapterUrl).resolve(raw).toString();
    } catch (_) {
      return null;
    }
  }

  /// Back-compat wrapper — returns just the attached count.
  Future<int> rescanStorage() async => (await reindexStorage())?.attached ?? 0;

  /// Recreates a novel and its chapters from a folder's `index.json`.
  ///
  /// Marked `inLibrary` because someone who downloaded a novel plainly
  /// had it in their library — leaving it out would hide the very
  /// chapters this exists to recover.
  Future<int?> _importFromIndex(ChapterIndex index) async {
    try {
      return await _db.transaction(() async {
        await _db
            .into(_db.novels)
            .insert(
              NovelsCompanion.insert(
                sourceId: index.sourceId,
                url: index.novelUrl,
                title: index.novelTitle.isEmpty
                    ? index.novelUrl
                    : index.novelTitle,
                inLibrary: const Value(true),
                dateAdded: Value(DateTime.now()),
                dateAddedToLibrary: Value(DateTime.now()),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        // Same trap as the local-source importer: an IGNORED insert does
        // not advance SQLite's `last_insert_rowid`, so this hands back
        // whatever was inserted last on this connection — an unrelated
        // novel — and the `== 0` guard almost never fires. The chapters
        // below would then be attached to that novel.
        //
        // Resolve by the natural key the table is unique on, always. It
        // is one indexed lookup, and it is the only answer that cannot
        // be wrong.
        final resolved =
            await (_db.select(_db.novels)
                  ..where(
                    (t) =>
                        t.sourceId.equals(index.sourceId) &
                        t.url.equals(index.novelUrl),
                  )
                  ..limit(1))
                .getSingleOrNull();
        if (resolved == null) return null;
        final resolvedId = resolved.id;

        // Chapter NAMES are recovered from the file names, which is all
        // the manifest records; a later refresh from the source replaces
        // them with the real ones. `sourceOrder` follows the numeric
        // prefix so reading order survives until then.
        final fileNames = index.chapters.keys.toList()..sort();
        for (var i = 0; i < fileNames.length; i++) {
          await _db
              .into(_db.chapters)
              .insert(
                ChaptersCompanion.insert(
                  novelId: resolvedId,
                  url: index.chapters[fileNames[i]]!,
                  name: chapterNameFromFileName(fileNames[i]),
                  sourceOrder: Value(i),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }
        return resolvedId;
      });
    } catch (e) {
      if (kDebugMode) debugPrint('Import from index failed: $e');
      return null;
    }
  }

  Future<int?> _chapterIdFor(int novelId, String url) async {
    final row =
        await (_db.select(_db.chapters)
              ..where((t) => t.novelId.equals(novelId) & t.url.equals(url)))
            .getSingleOrNull();
    return row?.id;
  }

  /// Forgets a single download whose file has gone missing.
  ///
  /// The cheap, incremental counterpart to [reindexStorage]: the reader
  /// calls this the moment it tries to open a downloaded chapter and
  /// finds nothing there, so the UI self-corrects as you use the app
  /// instead of waiting for a full reindex.
  Future<void> forgetMissing(int chapterId) async {
    final row = await _row(chapterId);
    if (row == null) return;
    if (DownloadStatus.fromKey(row.status) != DownloadStatus.done) return;
    await (_db.delete(
      _db.downloads,
    )..where((t) => t.chapterId.equals(chapterId))).go();
  }
}

final downloadServiceProvider = FutureProvider<DownloadService>((ref) async {
  final db = ref.watch(databaseProvider);
  return DownloadService(
    db: db,
    // Resolved only when a chapter is actually FETCHED. Awaiting it here
    // made the whole service — and therefore every remove, cancel and
    // status read — block on the JS engine starting.
    plugins: () => ref.read(pluginServiceProvider.future),
    // Resolve the store lazily on every use so a folder the user picks
    // (or re-picks) mid-session takes effect without a restart.
    storeProvider: () => ref.read(chapterStoreProvider.future),
    // GUARDED, like every other fetch of a source-supplied URL. An image
    // `src` comes out of scraped chapter HTML, so it gets the same
    // treatment as a cover: no non-http schemes, no loopback or LAN or
    // metadata hosts, and every redirect hop re-checked — which
    // `CachedNetworkImage` cannot do, because it follows redirects with
    // its own client.
    fetchImageBytes: (url) async {
      final dio = await ref.read(dioProvider.future);
      final resp = await guardedFetch<List<int>>(
        dio,
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      return resp.data;
    },
    // Probe the reader's cached body via `Ref.exists` so we don't
    // accidentally trigger a fresh reader build (which would call
    // PluginService.getChapter via the network) just to check the
    // cache. Only when the reader has already loaded the chapter does
    // `exists` return true — then we hand back the EXACT raw plugin
    // response the reader stored, preserving the original envelope
    // shape (`{text: ...}` / `{paragraphs: ...}` / any extra
    // plugin-specific fields like illustrations or next_url). The
    // previous version wrapped only the normalized `state.paragraphs`
    // list, which silently dropped non-paragraphs fields and lost
    // original whitespace — meaning the same chapter saved before vs.
    // after reading produced different on-disk JSON. Result: tap
    // Download on a chapter you just read → file is byte-compatible
    // with one downloaded fresh from the source.
    cachedChapterBody: (chapterId) {
      final p = readerProvider(chapterId);
      if (!ref.exists(p)) return null;
      return ref.read(p).valueOrNull?.rawBody;
    },
    // Drop the reader's `ReaderState` cache for [chapterId] so a
    // re-open after a remove/cancel rebuilds the notifier and falls
    // through to a fresh fetch instead of serving the stale in-memory
    // body that used to be read from the deleted file. `invalidate`
    // is safe on a never-mounted provider — it just marks it dirty.
    invalidateChapterCache: (chapterId) =>
        ref.invalidate(readerProvider(chapterId)),
    notifications: ref.watch(notificationServiceProvider),
    settings: ref.watch(appSettingsServiceProvider),
  );
});

/// `chapterId → status` stream for chapter rows. Provider keeps it
/// shared so every Novel Details row in the same screen reads from a
/// single underlying Drift watch.
final downloadStatusesProvider = StreamProvider<Map<int, DownloadStatus>>((
  ref,
) async* {
  final svc = await ref.watch(downloadServiceProvider.future);
  yield* svc.watchStatuses();
});

/// One row of the Downloads Queue screen — download + chapter + novel
/// context joined together. Stream is driven by the `downloads` table
/// so per-row status changes propagate live to the UI.
typedef DownloadQueueRow = ({
  DownloadEntity download,
  ChapterEntity chapter,
  NovelEntity novel,
});

final downloadQueueRowsProvider = StreamProvider<List<DownloadQueueRow>>((ref) {
  final db = ref.watch(databaseProvider);
  final query =
      db.select(db.downloads).join([
        innerJoin(
          db.chapters,
          db.chapters.id.equalsExp(db.downloads.chapterId),
        ),
        innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
      ])..orderBy([
        OrderingTerm.desc(db.downloads.queuedAt),
        OrderingTerm.desc(db.downloads.id),
      ]);
  return query.watch().map(
    (rows) => rows
        .map(
          (row) => (
            download: row.readTable(db.downloads),
            chapter: row.readTable(db.chapters),
            novel: row.readTable(db.novels),
          ),
        )
        .toList(),
  );
});
