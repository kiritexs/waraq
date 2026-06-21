// Per-chapter download queue (v1).
//
// Persists state to the `downloads` Drift table (schema column `status`
// stores [DownloadStatus.key]) and writes the chapter body — serialised
// JSON of whatever `PluginService.getChapter` returned — to a file
// under `<appDocs>/chapters/<chapterId>.txt`.
//
// Single-concurrency worker loop:
//   1. `enqueue(chapterId)` upserts the row to `queued`, then calls
//      [_kick] which starts the worker if it's idle.
//   2. The worker picks the next `queued` row (oldest first by
//      `queuedAt`), flips it to `downloading`, invokes the plugin,
//      writes the file, flips to `done`. Failure flips to `failed`
//      with the exception message captured in `error`.
//   3. Loop repeats until no more queued rows remain.
//
// Retry / cancel are explicit user actions — the worker doesn't
// auto-retry. UI affordances live on chapter rows in Novel Details.
//
// `path_provider` is wrapped behind a factory so tests can inject a
// temp directory instead of touching the user's appDocs path.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/plugins/plugin_service.dart';
import '../../reader/data/reader_notifier.dart';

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

/// Resolves the on-disk directory where chapter files are written.
/// Injected via the provider so tests can hand in a `Directory.systemTemp`.
typedef DownloadsDirectoryProvider = Future<Directory> Function();

Future<Directory> _defaultChaptersDir() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory('${docs.path}/chapters');
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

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

class DownloadService {
  DownloadService({
    required AppDatabase db,
    required PluginService plugins,
    DownloadsDirectoryProvider? directoryProvider,
    ChapterBodyCacheLookup? cachedChapterBody,
    ChapterCacheInvalidator? invalidateChapterCache,
  }) : _db = db,
       _plugins = plugins,
       _directoryProvider = directoryProvider ?? _defaultChaptersDir,
       _cachedChapterBody = cachedChapterBody,
       _invalidateChapterCache = invalidateChapterCache;

  final AppDatabase _db;
  final PluginService _plugins;
  final DownloadsDirectoryProvider _directoryProvider;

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
      await _safeDelete(row.localPath!);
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
      if (row.localPath != null) await _safeDelete(row.localPath!);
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

  /// Picks `queued` rows one at a time and processes each. Idempotent
  /// — only one loop is active at any moment thanks to [_workerRunning].
  Future<void> _kick() async {
    if (_workerRunning) return;
    _workerRunning = true;
    try {
      while (true) {
        final next =
            await (_db.select(_db.downloads)
                  ..where((t) => t.status.equals(DownloadStatus.queued.key))
                  ..orderBy([(t) => OrderingTerm.asc(t.queuedAt)])
                  ..limit(1))
                .getSingleOrNull();
        if (next == null) break;
        await _process(next);
      }
    } finally {
      _workerRunning = false;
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
          cached ?? await _plugins.getChapter(novel.sourceId, chapter.url);

      // Re-check cancellation after the (slow) fetch.
      final stillLive = await _row(row.chapterId);
      if (stillLive == null ||
          stillLive.status == DownloadStatus.cancelled.key) {
        return;
      }

      // Atomic write: write a temp file then rename it into place, so a
      // crash mid-write can never leave a truncated `.txt` that later
      // reads as a valid (but corrupt) download.
      final dir = await _directoryProvider();
      final file = File('${dir.path}/${row.chapterId}.txt');
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(body));
      await tmp.rename(file.path);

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
                  localPath: Value(file.path),
                  completedAt: Value(DateTime.now()),
                  attempts: Value(row.attempts + 1),
                  error: const Value(null),
                ),
              );
      if (updated == 0) {
        await _safeDelete(file.path);
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('Download failed for chapter ${row.chapterId}: $e\n$st');
      }
      await _markFailed(row.chapterId, e.toString());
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
    // Don't overwrite a user cancellation (or an already-complete
    // download) with `failed`: when the user cancels mid-flight the
    // in-flight fetch still runs to completion and may throw on the way
    // out — that exception must not revive the row to `failed`.
    if (row != null &&
        (row.status == DownloadStatus.cancelled.key ||
            row.status == DownloadStatus.done.key)) {
      return;
    }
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
              attempts: Value((row?.attempts ?? 0) + 1),
            ),
            target: [_db.downloads.chapterId],
          ),
        );
  }

  Future<void> _safeDelete(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // Don't fail cancellation just because cleanup couldn't reach
      // the file — the row is already in the right state.
    }
  }
}

final downloadServiceProvider = FutureProvider<DownloadService>((ref) async {
  final db = ref.watch(databaseProvider);
  final plugins = await ref.watch(pluginServiceProvider.future);
  return DownloadService(
    db: db,
    plugins: plugins,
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
