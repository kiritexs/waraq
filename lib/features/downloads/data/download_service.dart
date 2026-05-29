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

class DownloadService {
  DownloadService({
    required AppDatabase db,
    required PluginService plugins,
    DownloadsDirectoryProvider? directoryProvider,
  }) : _db = db,
       _plugins = plugins,
       _directoryProvider = directoryProvider ?? _defaultChaptersDir;

  final AppDatabase _db;
  final PluginService _plugins;
  final DownloadsDirectoryProvider _directoryProvider;

  bool _workerRunning = false;

  // ─── Public API ────────────────────────────────────────────────────

  /// Upserts a `queued` row for [chapterId] and starts the worker if
  /// it's not already running.
  Future<void> enqueue(int chapterId) async {
    await _upsertStatus(
      chapterId,
      DownloadStatus.queued,
      queuedAt: DateTime.now(),
      clearError: true,
    );
    unawaited(_kick());
  }

  /// Enqueues every chapter in [chapterIds] in a single transaction.
  /// Used by the Novel Details multi-select Download action.
  Future<void> enqueueMany(Iterable<int> chapterIds) async {
    if (chapterIds.isEmpty) return;
    final now = DateTime.now();
    await _db.batch((b) {
      for (final id in chapterIds) {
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

  /// Flips the row to `cancelled`. If the chapter is currently being
  /// downloaded, the worker checks the status field after each await
  /// and bails out before the file write happens.
  Future<void> cancel(int chapterId) async {
    final row = await _row(chapterId);
    if (row == null) return;
    await _upsertStatus(chapterId, DownloadStatus.cancelled, clearError: true);
    if (row.localPath != null) {
      await _safeDelete(row.localPath!);
    }
  }

  /// Resets a `failed` (or `cancelled`) row to `queued` and re-kicks
  /// the worker. No-op if the row is already in flight or done.
  Future<void> retry(int chapterId) => enqueue(chapterId);

  /// Deletes the row + on-disk file. Used by the "Remove download"
  /// affordance to free space.
  Future<void> remove(int chapterId) async {
    final row = await _row(chapterId);
    if (row == null) return;
    if (row.localPath != null) await _safeDelete(row.localPath!);
    await (_db.delete(
      _db.downloads,
    )..where((t) => t.chapterId.equals(chapterId))).go();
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
    await _upsertStatus(row.chapterId, DownloadStatus.downloading);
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

      final body = await _plugins.getChapter(novel.sourceId, chapter.url);
      final dir = await _directoryProvider();
      final file = File('${dir.path}/${row.chapterId}.txt');
      await file.writeAsString(jsonEncode(body));

      // Re-check cancellation after the await chain.
      final stillLive = await _row(row.chapterId);
      if (stillLive?.status == DownloadStatus.cancelled.key) {
        await _safeDelete(file.path);
        return;
      }

      await (_db.update(
        _db.downloads,
      )..where((t) => t.chapterId.equals(row.chapterId))).write(
        DownloadsCompanion(
          status: const Value('done'),
          localPath: Value(file.path),
          completedAt: Value(DateTime.now()),
          attempts: Value(row.attempts + 1),
          error: const Value(null),
        ),
      );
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
  return DownloadService(db: db, plugins: plugins);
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
