// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The library update: check novels for new chapters.
//
// Follows how Mihon's LibraryUpdateWorker behaves (checked against
// mihonapp/mihon main), shaped by what Waraq is:
//
//   * WHICH novels: `library_update_rules.dart` — the request (library,
//     one category, explicit novels), the category scope, smart update.
//   * PARALLEL per source: up to [kParallelUpdateSources] sources at once,
//     one novel at a time within a source — never two requests at once to
//     the same site. Mihon runs 5; the plugin worker keeps 6 runtimes and
//     at most 3 per plugin, so 3 leaves half the pool for whatever the user
//     is browsing or downloading while an update runs.
//   * ONE AT A TIME, everywhere: the [UpdateLease] row, which the app engine
//     and the WorkManager engine both see. A second request gets
//     [LibraryRefreshResult.alreadyRunning] instead of a second sweep.
//   * CANCEL: a request on the lease (from any engine) or [cancel]; checked
//     before every novel. The novel already in flight finishes — its
//     request runs in the plugin isolate and cannot be torn down — and its
//     result is kept.
//   * AFTERWARDS, in Mihon's order: new-chapter notifications, then new
//     chapters queued for download, then the failure report; the failures
//     are also kept for the errors screen.
//
// Every novel's chapters are persisted with the same upsert as Novel
// Details, so `isRead` / `isBookmarked` / progress survive an update.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/covers/cover_storage_service.dart';
import '../../../core/database/chapter_repository.dart';
import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/plugins/plugin_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/fetch_interval.dart';
import '../../../core/utils/logger.dart';
import '../../../core/utils/source_health.dart';
import '../../novel_details/data/novel_title_from_details.dart';
import '../../downloads/data/download_service.dart' show queueDownloads;
import 'library_update_rules.dart';
import '../../../core/utils/error_messages.dart' show pluginErrorDetail;
import 'update_error_log.dart';
import 'update_lease.dart';

/// Sources checked at once. See the header for why 3 and not Mihon's 5.
const int kParallelUpdateSources = 3;

/// Live progress of a running update.
class LibraryUpdateProgress {
  const LibraryUpdateProgress({
    required this.done,
    required this.total,
    required this.current,
  });

  /// Novels finished (updated or failed).
  final int done;

  /// Novels this update will check, after smart update.
  final int total;

  /// Titles being checked right now — one per busy source.
  final List<String> current;

  @override
  bool operator ==(Object other) =>
      other is LibraryUpdateProgress &&
      other.done == done &&
      other.total == total &&
      _listEquals(other.current, current);

  @override
  int get hashCode => Object.hash(done, total, Object.hashAll(current));
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Outcome of one update.
class LibraryRefreshResult {
  const LibraryRefreshResult({
    required this.succeeded,
    required this.failed,
    required this.errors,
    this.skipped = 0,
    this.checked = 0,
    this.cancelled = false,
    this.alreadyRunning = false,
  });

  /// Another update holds the lease; nothing was done.
  static const LibraryRefreshResult running = LibraryRefreshResult(
    succeeded: 0,
    failed: 0,
    errors: {},
    alreadyRunning: true,
  );

  /// Novels refreshed successfully.
  final int succeeded;

  /// Novels whose refresh threw.
  final int failed;

  /// The thrown errors, by `novels.id` — for classification and logs,
  /// never for display.
  final Map<int, Object> errors;

  /// Novels smart update left alone.
  final int skipped;

  /// Novels this update set out to check (after smart update).
  final int checked;

  /// Stopped before every target was checked.
  final bool cancelled;

  final bool alreadyRunning;

  bool get hasFailures => failed > 0;
}

/// What a finished update tells the user, decided when it finishes.
///
/// A manual update the user is watching should not also ping them — the
/// Updates list is showing the answer. One that finished after they left
/// the app is exactly what the notifications are for.
typedef AnnouncePredicate = bool Function();

bool _always() => true;

/// One run's stop signal. Per run, not per service: the service is shared,
/// and a flag on it was reset by the next run's start — a Cancel tapped
/// while an update was still starting was wiped before it was ever read.
class UpdateCancelToken {
  bool _cancelled = false;

  /// The lease went to another run; stop, and write nothing.
  bool _leaseLost = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;
}

class LibraryRefreshService {
  LibraryRefreshService({
    required AppDatabase db,
    required PluginService service,
    required AppSettingsService settings,
    CoverStorageService? covers,
    NotificationService notifications = const NoopNotificationService(),
    Future<int> Function(Iterable<int> chapterIds)? queueDownloads,
    DateTime Function() clock = DateTime.now,
    int parallelSources = kParallelUpdateSources,
    Duration heartbeat = kUpdateLeaseHeartbeat,
  }) : _db = db,
       _service = service,
       _settings = settings,
       _covers = covers,
       _notifications = notifications,
       _queueDownloads = queueDownloads,
       _clock = clock,
       _parallelSources = parallelSources,
       _heartbeat = heartbeat;

  final AppDatabase _db;
  final PluginService _service;
  final AppSettingsService _settings;

  /// Null when cover persistence is unavailable (tests). When present, a
  /// refresh that changes a novel's cover URL re-downloads the saved copy.
  final CoverStorageService? _covers;

  final NotificationService _notifications;

  /// Queues new chapters for download. Null disables the feature (tests,
  /// and anything that cannot download).
  final Future<int> Function(Iterable<int> chapterIds)? _queueDownloads;

  final DateTime Function() _clock;
  final int _parallelSources;
  final Duration _heartbeat;

  /// The token of the run in progress in this service, if any.
  UpdateCancelToken? _current;

  /// Stops the update running in THIS service. One running in another
  /// engine is reached through [UpdateLease.requestCancel] instead.
  void cancel() => _current?.cancel();

  /// The whole library — what the background job runs.
  Future<LibraryRefreshResult> refreshAll({bool notify = false}) => run(
    const LibraryUpdateRequest.library(),
    showProgress: notify,
    announce: notify ? _always : () => false,
  );

  /// Runs [request].
  ///
  /// [showProgress] posts the library-progress notification (the
  /// background job; an update in the app shows its progress through the
  /// foreground service instead). [announce] is asked once, at the end:
  /// true posts the new-chapter and failure notifications.
  Future<LibraryRefreshResult> run(
    LibraryUpdateRequest request, {
    bool showProgress = false,
    AnnouncePredicate announce = _always,
    void Function(LibraryUpdateProgress progress)? onProgress,
    UpdateCancelToken? cancelToken,
  }) async {
    // The caller's token may already be cancelled (Cancel tapped while
    // starting): that is honoured, never reset.
    final token = cancelToken ?? UpdateCancelToken();
    if (token.isCancelled) {
      return const LibraryRefreshResult(
        succeeded: 0,
        failed: 0,
        errors: {},
        cancelled: true,
      );
    }
    final lease = UpdateLease(_db, clock: _clock);
    if (!await lease.acquire()) return LibraryRefreshResult.running;
    _current = token;

    // The heartbeat keeps the lease from going stale, and is how a cancel
    // requested from another engine reaches this one. Writes only to THIS
    // run's token, so a beat still in flight after the run ends harms
    // nothing.
    final beat = Timer.periodic(_heartbeat, (_) async {
      try {
        switch (await lease.heartbeat()) {
          case LeaseStatus.held:
            break;
          case LeaseStatus.cancelRequested:
            token.cancel();
          case LeaseStatus.lost:
            token
              .._leaseLost = true
              ..cancel();
        }
      } catch (e) {
        // A failed beat is not a reason to stop: the next one retries, and
        // the lease only goes stale after several missed.
        log.w('[updates] lease heartbeat failed: $e');
      }
    });

    try {
      return await _sweep(
        request,
        token,
        showProgress: showProgress,
        announce: announce,
        onProgress: onProgress,
      );
    } finally {
      beat.cancel();
      if (identical(_current, token)) _current = null;
      // A lost lease belongs to the run that took it — leave it alone.
      if (!token._leaseLost) await lease.release();
    }
  }

  Future<LibraryRefreshResult> _sweep(
    LibraryUpdateRequest request,
    UpdateCancelToken token, {
    required bool showProgress,
    required AnnouncePredicate announce,
    void Function(LibraryUpdateProgress progress)? onProgress,
  }) async {
    final now = _clock();
    final library = await _loadCandidates();
    final existingCategories = {
      for (final c in await _db.select(_db.categories).get()) c.id,
    };
    // A category deleted after it was picked would otherwise linger in the
    // scope — and an include list naming only deleted categories would
    // quietly update nothing at all.
    final scope = (await _settings.getLibraryUpdateCategories()).restrictedTo(
      existingCategories,
    );
    final rules = await _settings.getSmartUpdateRules();

    final selected = selectTargets(library, request, scope);
    final targets = <UpdateCandidate>[];
    var skipped = 0;
    for (final c in selected) {
      final reason = request.isExplicit ? null : skipReasonFor(c, rules, now);
      if (reason == null) {
        targets.add(c);
      } else {
        skipped++;
      }
    }
    if (skipped > 0) log.i('[updates] smart update skipped $skipped novels');

    // Anything inserted after this instant is new. `dateFetch` is set on
    // INSERT only (see upsertChapters), so the window is exact.
    final sweepStart = _clock();
    // A novel with no chapters before this update is a first fetch — a
    // backlog, not news — and is left out of notifications and downloads.
    final hadChapters = {
      for (final c in targets)
        if (c.totalChapters > 0) c.novel.id,
    };

    var done = 0;
    var ok = 0;
    final errors = <int, Object>{};
    final failures = <UpdateFailure>[];
    final okBySource = <String, int>{};
    final failBySource = <String, int>{};
    final current = <String>[];
    var lastPosted = DateTime.fromMillisecondsSinceEpoch(0);

    Future<void> report({bool force = false}) async {
      final progress = LibraryUpdateProgress(
        done: done,
        total: targets.length,
        current: List.unmodifiable(current),
      );
      onProgress?.call(progress);
      if (!showProgress) return;
      // Mihon throttles to one post per 500 ms: a notification per novel
      // on a fast library is a flickering shade and a rate-limited post.
      final at = _clock();
      if (!force && at.difference(lastPosted) < _progressThrottle) return;
      lastPosted = at;
      await _notifications.showSweepProgress(
        novelTitle: current.join('\n'),
        current: done,
        total: targets.length,
      );
    }

    Future<void> updateOne(UpdateCandidate c) async {
      final novel = c.novel;
      var checking = false;
      try {
        // Removed from the library while the update was queued behind
        // other novels: Mihon re-checks too, so a removal is respected at
        // once. Inside the try: a busy database here is this novel's
        // failure, not the whole update's.
        if (!await _stillInLibrary(novel.id)) return;
        checking = true;
        current.add(novel.title);
        await report();
        final details = await _service.getNovelDetails(
          novel.sourceId,
          novel.url,
        );
        await _persist(novel, details);
        ok++;
        okBySource[novel.sourceId] = (okBySource[novel.sourceId] ?? 0) + 1;
      } catch (e) {
        errors[novel.id] = e;
        final kind = classifyUpdateError(e);
        failures.add(
          UpdateFailure(
            novelId: novel.id,
            novelTitle: novel.title,
            sourceId: novel.sourceId,
            kind: kind,
            detail: kind == UpdateErrorKind.source
                ? pluginErrorDetail(e)
                : null,
          ),
        );
        failBySource[novel.sourceId] = (failBySource[novel.sourceId] ?? 0) + 1;
      } finally {
        if (checking) current.remove(novel.title);
        done++;
      }
      await report();
    }

    final groups = groupBySource(targets);
    var nextGroup = 0;
    Future<void> worker() async {
      while (!token.isCancelled && nextGroup < groups.length) {
        final group = groups[nextGroup++];
        for (final c in group) {
          if (token.isCancelled) return;
          await updateOne(c);
        }
      }
    }

    await report(force: true);
    await Future.wait([
      for (var i = 0; i < _parallelSources && i < groups.length; i++) worker(),
    ]);
    final cancelled = token.isCancelled;
    if (showProgress) {
      await _notifications.cancel(NotificationIds.librarySweepProgress);
    }
    final result = LibraryRefreshResult(
      succeeded: ok,
      failed: failures.length,
      errors: errors,
      skipped: skipped,
      checked: targets.length,
      cancelled: cancelled,
    );
    // Another run took the lease (this one was frozen past its staleness):
    // that run owns the log, the stamp and the news now.
    if (token._leaseLost) return result;

    await _recordSourceHealth(
      okBySource: okBySource,
      failBySource: failBySource,
    );

    // Nothing is announced and nothing downloaded after a cancel, as in
    // Mihon: "stop" means stop, not "stop checking but act on what you
    // found".
    final shouldAnnounce = !cancelled && announce();
    if (shouldAnnounce && await _settings.getNotifyNewChapters()) {
      await _announceNewChapters(sweepStart, hadChapters);
    }
    if (!cancelled) await _queueNewDownloads(sweepStart, hadChapters);
    // The failure report is not gated on the new-chapters switch: turning
    // off good news is not asking to hide that a source stopped answering.
    if (shouldAnnounce && failures.isNotEmpty) {
      await _notifications.showSweepFailed(failedCount: failures.length);
    }

    try {
      await _settings.setUpdateErrorLog(
        UpdateErrorLog(at: _clock(), failures: failures),
      );
    } catch (e) {
      log.w('[updates] could not save the error log: $e');
    }
    // Stamped even on partial failure: the "last updated" line should
    // advance, and the next update picks up anything missed.
    await _settings.stampRefreshNow();
    return result;
  }

  static const Duration _progressThrottle = Duration(milliseconds: 500);

  /// Every library novel with what smart update and scoping need, in three
  /// queries rather than three per novel.
  Future<List<UpdateCandidate>> _loadCandidates() async {
    final novels = await (_db.select(
      _db.novels,
    )..where((t) => t.inLibrary.equals(true))).get();
    if (novels.isEmpty) return const [];

    final categories = <int, Set<int>>{};
    for (final link in await _db.select(_db.novelCategories).get()) {
      categories.putIfAbsent(link.novelId, () => {}).add(link.categoryId);
    }

    final total = _db.chapters.id.count();
    final read = _db.chapters.id.count(
      filter: _db.chapters.isRead.equals(true),
    );
    final counts = <int, ({int total, int read})>{};
    final rows =
        await (_db.selectOnly(_db.chapters)
              ..addColumns([_db.chapters.novelId, total, read])
              ..groupBy([_db.chapters.novelId]))
            .get();
    for (final row in rows) {
      final id = row.read(_db.chapters.novelId);
      if (id == null) continue;
      counts[id] = (total: row.read(total) ?? 0, read: row.read(read) ?? 0);
    }

    return [
      for (final n in novels)
        UpdateCandidate(
          novel: n,
          categoryIds: categories[n.id] ?? const {},
          totalChapters: counts[n.id]?.total ?? 0,
          readChapters: counts[n.id]?.read ?? 0,
        ),
    ];
  }

  Future<bool> _stillInLibrary(int novelId) async {
    final row =
        await (_db.selectOnly(_db.novels)
              ..addColumns([_db.novels.inLibrary])
              ..where(_db.novels.id.equals(novelId)))
            .getSingleOrNull();
    return row?.read(_db.novels.inLibrary) ?? false;
  }

  /// Chapters this update inserted, per novel that had chapters before,
  /// oldest first.
  Future<Map<int, List<ChapterEntity>>> _newChapters(
    DateTime since,
    Set<int> hadChaptersBefore,
  ) async {
    final query =
        _db.select(_db.chapters).join([
            innerJoin(
              _db.novels,
              _db.novels.id.equalsExp(_db.chapters.novelId),
            ),
          ])
          ..where(
            _db.novels.inLibrary.equals(true) &
                _db.chapters.dateFetch.isBiggerOrEqualValue(since),
          )
          ..orderBy([OrderingTerm.asc(_db.chapters.sourceOrder)]);
    final byNovel = <int, List<ChapterEntity>>{};
    for (final row in await query.get()) {
      final chapter = row.readTable(_db.chapters);
      if (!hadChaptersBefore.contains(chapter.novelId)) continue;
      byNovel.putIfAbsent(chapter.novelId, () => []).add(chapter);
    }
    return byNovel;
  }

  /// One notification per novel that gained chapters, under one summary.
  ///
  /// Grouped rather than flat: a dozen separate notifications is a shade
  /// the user clears without reading. The summary is the one that sounds.
  Future<void> _announceNewChapters(
    DateTime since,
    Set<int> hadChaptersBefore,
  ) async {
    try {
      final byNovel = await _newChapters(since, hadChaptersBefore);
      if (byNovel.isEmpty) return;
      final titles = <int, String>{
        for (final n in await (_db.select(
          _db.novels,
        )..where((t) => t.id.isIn(byNovel.keys))).get())
          n.id: n.title,
      };
      var chapterTotal = 0;
      for (final entry in byNovel.entries) {
        chapterTotal += entry.value.length;
        await _notifications.showNewChapters(
          novelId: entry.key,
          novelTitle: titles[entry.key] ?? '',
          chapterNames: [for (final c in entry.value) c.name],
          totalNew: entry.value.length,
        );
      }
      // The summary comes LAST: Android groups children under a summary
      // that already exists, and posting it first flashes the first child
      // ungrouped.
      await _notifications.showNewChaptersSummary(
        novelCount: byNovel.length,
        chapterCount: chapterTotal,
      );
    } catch (e) {
      // Telling the user is the reward, not the work: a failure here must
      // not fail an update that succeeded.
      log.w('[updates] new-chapter notification failed: $e');
    }
  }

  /// Queues this update's new chapters for download, if the user asked
  /// for that, for novels in the download scope.
  Future<void> _queueNewDownloads(
    DateTime since,
    Set<int> hadChaptersBefore,
  ) async {
    final queue = _queueDownloads;
    if (queue == null) return;
    try {
      if (!await _settings.getDownloadNewChapters()) return;
      final byNovel = await _newChapters(since, hadChaptersBefore);
      if (byNovel.isEmpty) return;
      final existing = {
        for (final c in await _db.select(_db.categories).get()) c.id,
      };
      final stored = await _settings.getDownloadNewCategories();
      final scope = stored.restrictedTo(existing);
      // Unlike the update scope, this one fails CLOSED: an include list
      // whose every category was deleted must not widen to "every
      // category" — that would download the whole library, storage and
      // data the user opted out of.
      if (stored.included.isNotEmpty && scope.included.isEmpty) return;
      final categories = <int, Set<int>>{};
      for (final link in await (_db.select(
        _db.novelCategories,
      )..where((t) => t.novelId.isIn(byNovel.keys))).get()) {
        categories.putIfAbsent(link.novelId, () => {}).add(link.categoryId);
      }
      final ids = [
        for (final entry in byNovel.entries)
          if (scope.allows(categories[entry.key] ?? const {}))
            for (final c in entry.value) c.id,
      ];
      final queued = await queue(ids);
      if (queued > 0) log.i('[updates] queued $queued new chapters');
    } catch (e) {
      log.w('[updates] could not queue new chapters: $e');
    }
  }

  /// Persists this update's verdict on each source it touched. The rule
  /// lives in `resolveSourceHealth` — one failed novel is not a failed
  /// source.
  Future<void> _recordSourceHealth({
    required Map<String, int> okBySource,
    required Map<String, int> failBySource,
  }) async {
    try {
      final current = await _settings.getFailingSources();
      final next = resolveSourceHealth(
        current: current,
        okBySource: okBySource,
        failBySource: failBySource,
        now: _clock(),
      );
      // Only write on a change — the value is watched.
      if (next.length != current.length ||
          next.keys.any((k) => !current.containsKey(k))) {
        await _settings.setFailingSources(next);
      }
    } catch (e) {
      log.w('[updates] could not record source health: $e');
    }
  }

  /// Updates the novel's metadata, then upserts + prunes its chapters via
  /// [upsertChapters] — reading state survives.
  Future<void> _persist(NovelEntity novel, Map<String, dynamic> details) async {
    final author = details['author'] as String?;
    final description = details['description'] as String?;
    final status = details['status'] as String?;
    final coverUrl = (details['coverUrl'] as String?)?.isNotEmpty == true
        ? details['coverUrl'] as String
        : novel.coverUrl;
    final genresList = (details['genres'] as List?)?.cast<String>() ?? const [];

    await (_db.update(_db.novels)..where((t) => t.id.equals(novel.id))).write(
      NovelsCompanion(
        title: titleFromDetails(details),
        author: Value(author),
        description: Value(description),
        status: Value(status),
        coverUrl: Value(coverUrl),
        genres: Value(jsonEncode(genresList)),
        lastUpdateCheck: Value(_clock()),
      ),
    );

    // Sync the saved cover — overwrite on URL change, no-op otherwise.
    // Not awaited, so image downloads never lengthen the update; failures
    // are the cover store's to log.
    final covers = _covers;
    if (covers != null && coverUrl != null && coverUrl.isNotEmpty) {
      unawaited(
        covers
            .saveCover(
              novelId: novel.id,
              coverUrl: coverUrl,
              sourceId: novel.sourceId,
              overwrite: coverUrl != novel.coverUrl,
            )
            .catchError((Object e) {
              log.w('[updates] cover refresh failed for ${novel.id}: $e');
              return null;
            }),
      );
    }

    final chapters =
        (details['chapters'] as List?)?.cast<Map<String, dynamic>>() ??
        const [];
    await upsertChapters(_db, novel.id, chapters, novelTitle: novel.title);
    await _recomputeSchedule(novel.id);
  }

  /// Re-estimates this novel's release cadence from its chapter dates.
  ///
  /// Runs AFTER the upsert so it sees the chapter that just arrived — a
  /// release resets the clock. Best-effort: a failed estimate leaves the
  /// columns null, which reads as "always due".
  Future<void> _recomputeSchedule(int novelId) async {
    try {
      final rows =
          await (_db.selectOnly(_db.chapters)
                ..addColumns([_db.chapters.dateUpload, _db.chapters.dateFetch])
                ..where(_db.chapters.novelId.equals(novelId)))
              .get();
      if (rows.isEmpty) return;

      final uploads = <DateTime>[];
      final fetches = <DateTime>[];
      for (final r in rows) {
        final u = r.read(_db.chapters.dateUpload);
        if (u != null) uploads.add(u);
        final f = r.read(_db.chapters.dateFetch);
        if (f != null) fetches.add(f);
      }

      final interval = estimateFetchInterval(
        uploadDates: uploads,
        fetchDates: fetches,
      );
      // "Last release" is the newest date we have, preferring what the
      // source published over when we happened to see it.
      final newest = [...uploads, ...fetches]
          .where((d) => d.millisecondsSinceEpoch > 0)
          .fold<DateTime?>(
            null,
            (acc, d) => acc == null || d.isAfter(acc) ? d : acc,
          );
      final now = _clock();
      final next = nextUpdateFor(
        lastUpdate: newest ?? now,
        interval: interval,
        now: now,
      );

      await (_db.update(_db.novels)..where((t) => t.id.equals(novelId))).write(
        NovelsCompanion(
          fetchInterval: Value(interval),
          nextUpdate: Value(next),
        ),
      );
    } catch (e) {
      // The chapters are already saved; an estimate is not worth failing
      // the novel over.
      log.w('[updates] schedule estimate failed for $novelId: $e');
    }
  }
}

/// The service, assembled the same way in the app and in the background
/// job (which builds it through its own ProviderContainer).
final libraryRefreshServiceProvider = FutureProvider<LibraryRefreshService>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  final service = await ref.watch(pluginServiceProvider.future);
  final settings = ref.watch(appSettingsServiceProvider);
  final notifications = ref.watch(notificationServiceProvider);
  // Best-effort: the cover service errors without path_provider (widget
  // tests) — updates still work, just without cover persistence.
  CoverStorageService? covers;
  try {
    covers = await ref.watch(coverStorageProvider.future);
  } catch (e) {
    log.w('[updates] cover storage unavailable: $e');
    covers = null;
  }
  return LibraryRefreshService(
    db: db,
    service: service,
    settings: settings,
    covers: covers,
    notifications: notifications,
    // Rows only — see `queueDownloads`. The app's download service starts
    // them; in the app, the controller kicks it after the update.
    queueDownloads: (ids) => queueDownloads(db, ids),
  );
});
