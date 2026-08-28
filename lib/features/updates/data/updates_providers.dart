// Riverpod providers for the Updates tab — Phase 4.6.
//
// Defines "updates" as: **unread** chapters of **library novels**,
// ordered by `date_upload` desc (with `sourceOrder` as the tiebreaker
// for chapters that share — or lack — an explicit upload date). This is
// the simplest semantic that's useful end-to-end without an explicit
// "since last check" watermark; refine to a delta-based feed in a
// post-MVP iteration if usage warrants.
//
// The refresh service iterates over every library novel, calls
// `PluginService.getNovelDetails`, and upserts metadata + chapters via
// the same Drift Companion semantics as `NovelDetailsNotifier._persist`
// — so existing `isRead` / `isBookmarked` / `scrollPosition` are
// preserved while new chapters appear in the feed automatically.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/covers/cover_storage_service.dart';
import '../../../core/database/chapter_repository.dart';
import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/plugins/plugin_service.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/utils/logger.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/source_health.dart';
import '../../../core/utils/fetch_interval.dart';

/// One row of the Updates feed — joined chapter + parent novel.
typedef UpdatesRow = ({ChapterEntity chapter, NovelEntity novel});

/// The ONE definition of "an update": a library novel's UNREAD chapter
/// that was first fetched (`dateFetch`) after the novel was added to
/// the library (`dateAddedToLibrary`) — i.e. genuinely new, not the
/// backlog that already existed when the user added it.
///
/// Shared by the feed and the nav badge on purpose. They were written
/// separately once and drifted: the badge counted the whole unread
/// backlog while the feed listed only new chapters, so a library of any
/// size wore a permanent "99+" over a screen with nothing on it, and
/// no action the user could take would clear it. Anything that counts
/// or lists updates goes through here.
Expression<bool> updatesFilter(AppDatabase db) =>
    db.novels.inLibrary.equals(true) &
    db.chapters.isRead.equals(false) &
    db.chapters.dateFetch.isNotNull() &
    db.chapters.dateFetch.isBiggerThan(db.novels.dateAddedToLibrary);

/// Streams unread chapters from library novels, ordered by
/// `date_upload` desc. Chapters without an explicit `date_upload` come
/// last (SQLite sorts `NULL` first under DESC; we coerce via the
/// secondary sort on `sourceOrder` to keep order stable).
final updatesProvider = StreamProvider<List<UpdatesRow>>((ref) {
  final db = ref.watch(databaseProvider);
  final query =
      db.select(db.chapters).join([
          innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
        ])
        // `dateFetch` (not the source's `dateUpload`) is the boundary
        // because many sources publish unparseable relative dates →
        // null `dateUpload`. See [updatesFilter].
        ..where(updatesFilter(db))
        ..orderBy([
          OrderingTerm(
            expression: db.chapters.dateFetch,
            mode: OrderingMode.desc,
            nulls: NullsOrder.last,
          ),
          OrderingTerm(
            expression: db.chapters.dateUpload,
            mode: OrderingMode.desc,
            nulls: NullsOrder.last,
          ),
          OrderingTerm.asc(db.chapters.sourceOrder),
        ]);

  return query.watch().map(
    (rows) => rows
        .map(
          (row) => (
            chapter: row.readTable(db.chapters),
            novel: row.readTable(db.novels),
          ),
        )
        .toList(),
  );
});

/// Outcome of a library-wide refresh — summary the UI snackbars off of.
class LibraryRefreshResult {
  const LibraryRefreshResult({
    required this.succeeded,
    required this.failed,
    required this.errors,
  });

  /// Number of novels that were refreshed successfully.
  final int succeeded;

  /// Number of novels whose `getNovelDetails` call threw.
  final int failed;

  /// Per-novel error messages — keyed by `novels.id`. Useful for
  /// debug log surfaces; not shown in the regular UI.
  final Map<int, String> errors;

  bool get hasFailures => failed > 0;
}

/// Service that refreshes every library novel by calling
/// `PluginService.getNovelDetails` and persisting the result.
class LibraryRefreshService {
  LibraryRefreshService({
    required AppDatabase db,
    required PluginService service,
    required AppSettingsService settings,
    CoverStorageService? covers,
    NotificationService notifications = const NoopNotificationService(),
  }) : _db = db,
       _service = service,
       _settings = settings,
       _covers = covers,
       _notifications = notifications;

  final AppDatabase _db;
  final PluginService _service;
  final AppSettingsService _settings;

  /// Optional — null when cover persistence is unavailable (tests).
  /// When present, a refresh that changes a library novel's cover URL
  /// re-downloads the locally-saved copy.
  final CoverStorageService? _covers;

  final NotificationService _notifications;

  /// [notify] posts progress and a new-chapters summary. Off for the
  /// pull-to-refresh case, where the user is already looking at the
  /// screen that is about to show the answer — a notification for
  /// something you are watching happen is noise.
  Future<LibraryRefreshResult> refreshAll({bool notify = false}) async {
    final libraryNovels = await (_db.select(
      _db.novels,
    )..where((t) => t.inLibrary.equals(true))).get();
    // Anything inserted after this instant is new. `dateFetch` is set
    // on INSERT ONLY (see upsertChapters), so this window is exact and
    // costs nothing to maintain.
    final sweepStart = DateTime.now();
    // Novels that had no chapters at all beforehand are excluded from
    // the notification: their first fetch is a BACKLOG, not an update,
    // and "847 new chapters" is not news.
    final hadChapters = <int>{};
    var ok = 0;
    var fail = 0;
    final errors = <int, String>{};
    // Per-source tallies, so a source that answered for nothing at all
    // can be told apart from one novel whose page 404'd.
    final okBySource = <String, int>{};
    final failBySource = <String, int>{};
    for (var i = 0; i < libraryNovels.length; i++) {
      final novel = libraryNovels[i];
      if (notify) {
        await _notifications.showSweepProgress(
          novelTitle: novel.title,
          current: i + 1,
          total: libraryNovels.length,
        );
      }
      try {
        if (await _hasChapters(novel.id)) hadChapters.add(novel.id);
        final details = await _service.getNovelDetails(
          novel.sourceId,
          novel.url,
        );
        await _persist(novel, details);
        ok++;
        okBySource[novel.sourceId] = (okBySource[novel.sourceId] ?? 0) + 1;
      } catch (e) {
        fail++;
        errors[novel.id] = e.toString();
        failBySource[novel.sourceId] = (failBySource[novel.sourceId] ?? 0) + 1;
      }
      // Yield to the event loop between novels so Flutter can draw
      // frames + handle taps. The plugin engine is pinned to the
      // main isolate (CLAUDE.md locked decision — channels can't
      // bridge to Dart-side Dio across isolates), so this is the
      // cheapest way to keep the UI breathable during a full sweep.
      if (i < libraryNovels.length - 1) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    await _recordSourceHealth(
      okBySource: okBySource,
      failBySource: failBySource,
    );
    if (notify) {
      await _notifications.cancel(NotificationIds.librarySweepProgress);
      // The switch in Settings has to actually gate the post, not just
      // the channel: a user who turned this off and still gets pinged
      // will conclude the setting is decorative and stop trusting the
      // rest of them.
      if (await _settings.getNotifyNewChapters()) {
        await _announceNewChapters(sweepStart, hadChapters);
      }
      // The FAILURE report is NOT gated on the new-chapters switch.
      // Turning off "tell me about new chapters" is a request for less
      // good news, not an instruction to hide the fact that a source
      // has stopped answering — and that failure is the only signal the
      // user gets that a novel has silently stopped updating.
      if (fail > 0) {
        await _notifications.showSweepFailed(failedCount: fail);
      }
    }
    // Stamp the refresh window even on partial failure — users still
    // want the AppBar subtitle to advance, and the next refresh will
    // pick up anything we missed.
    await _settings.stampRefreshNow();
    return LibraryRefreshResult(succeeded: ok, failed: fail, errors: errors);
  }

  Future<bool> _hasChapters(int novelId) async {
    final count = _db.chapters.id.count();
    final query = _db.selectOnly(_db.chapters)
      ..addColumns([count])
      ..where(_db.chapters.novelId.equals(novelId));
    final row = await query.getSingleOrNull();
    return (row?.read(count) ?? 0) > 0;
  }

  /// Posts one notification per novel that gained chapters, under a
  /// single summary.
  ///
  /// Grouped rather than flat: a sweep across a large library can touch
  /// a dozen novels at once, and a dozen separate notifications is a
  /// shade the user clears without reading. The summary is also the
  /// only one that makes a sound.
  Future<void> _announceNewChapters(
    DateTime since,
    Set<int> hadChaptersBefore,
  ) async {
    try {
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

      final rows = await query.get();
      final byNovel = <int, List<ChapterEntity>>{};
      final titles = <int, String>{};
      for (final row in rows) {
        final chapter = row.readTable(_db.chapters);
        final novel = row.readTable(_db.novels);
        if (!hadChaptersBefore.contains(novel.id)) continue;
        byNovel.putIfAbsent(novel.id, () => []).add(chapter);
        titles[novel.id] = novel.title;
      }
      if (byNovel.isEmpty) return;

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
      // that already exists, and posting it first makes the first child
      // flash ungrouped.
      await _notifications.showNewChaptersSummary(
        novelCount: byNovel.length,
        chapterCount: chapterTotal,
      );
    } catch (e) {
      // Telling the user about new chapters is the reward, not the
      // work. A failure here must not fail a sweep that succeeded.
      log.w('[updates] new-chapter notification failed: $e');
    }
  }

  /// Persists this sweep's verdict on each source it touched.
  ///
  /// The rule itself lives in `resolveSourceHealth` — see there for
  /// why one failed novel is not a failed source.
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
        now: DateTime.now(),
      );
      // Only write on an actual change — the value is watched, and a
      // no-op write would wake every listener after every refresh.
      if (next.length != current.length ||
          next.keys.any((k) => !current.containsKey(k))) {
        await _settings.setFailingSources(next);
      }
    } catch (_) {
      // Health tracking is a nicety — never let it fail a refresh that
      // otherwise worked.
    }
  }

  /// Updates the novel's metadata, then upserts + prunes its chapters
  /// via the shared [upsertChapters] helper (same semantics as
  /// NovelDetailsNotifier — user reading state survives a refresh).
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
        author: Value(author),
        description: Value(description),
        status: Value(status),
        coverUrl: Value(coverUrl),
        genres: Value(jsonEncode(genresList)),
        lastUpdateCheck: Value(DateTime.now()),
      ),
    );

    // Sync the locally-saved cover — overwrite on URL change, no-op
    // when the file already exists and the URL is unchanged.
    // Fire-and-forget so the sweep's wall-clock isn't extended by
    // cover image downloads.
    final covers = _covers;
    if (covers != null && coverUrl != null && coverUrl.isNotEmpty) {
      unawaited(
        covers.saveCover(
          novelId: novel.id,
          coverUrl: coverUrl,
          sourceId: novel.sourceId,
          overwrite: coverUrl != novel.coverUrl,
        ),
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
  /// Runs AFTER the upsert so it sees the chapter that just arrived —
  /// which is the whole point: a release resets the clock. Best-effort;
  /// a failed estimate leaves the columns null, which reads as "always
  /// due" and simply costs one unnecessary check later.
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
      // source published over when we happened to see it. Falling back
      // to now for a source that dates nothing keeps the schedule
      // moving instead of anchoring it to the epoch.
      final newest = [...uploads, ...fetches]
          .where((d) => d.millisecondsSinceEpoch > 0)
          .fold<DateTime?>(
            null,
            (acc, d) => acc == null || d.isAfter(acc) ? d : acc,
          );
      final now = DateTime.now();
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
    } catch (_) {
      // Never let a scheduling estimate fail a refresh that otherwise
      // succeeded — the chapters are already saved by this point.
    }
  }
}

final libraryRefreshServiceProvider = FutureProvider<LibraryRefreshService>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  final service = await ref.watch(pluginServiceProvider.future);
  final settings = ref.watch(appSettingsServiceProvider);
  final notifications = ref.watch(notificationServiceProvider);
  // Best-effort: the cover service errors in environments without
  // path_provider (widget tests) — refresh must still work, just
  // without cover persistence.
  CoverStorageService? covers;
  try {
    covers = await ref.watch(coverStorageProvider.future);
  } catch (_) {
    covers = null;
  }
  return LibraryRefreshService(
    db: db,
    service: service,
    settings: settings,
    covers: covers,
    notifications: notifications,
  );
});
