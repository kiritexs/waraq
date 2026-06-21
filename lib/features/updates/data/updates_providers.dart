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
import '../../../core/settings/app_settings_service.dart';

/// One row of the Updates feed — joined chapter + parent novel.
typedef UpdatesRow = ({ChapterEntity chapter, NovelEntity novel});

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
        // Delta semantics: a library novel's UNREAD chapters that were
        // first fetched (`dateFetch`) AFTER the novel was added to the
        // library (`dateAddedToLibrary`). This excludes the backlog that
        // existed at add-time and keeps the feed to genuinely-new
        // chapters. `dateFetch` (not the source's `dateUpload`) is the
        // boundary because many sources publish unparseable relative
        // dates → null `dateUpload`.
        ..where(
          db.novels.inLibrary.equals(true) &
              db.chapters.isRead.equals(false) &
              db.chapters.dateFetch.isNotNull() &
              db.chapters.dateFetch.isBiggerThan(db.novels.dateAddedToLibrary),
        )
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
  }) : _db = db,
       _service = service,
       _settings = settings,
       _covers = covers;

  final AppDatabase _db;
  final PluginService _service;
  final AppSettingsService _settings;

  /// Optional — null when cover persistence is unavailable (tests).
  /// When present, a refresh that changes a library novel's cover URL
  /// re-downloads the locally-saved copy.
  final CoverStorageService? _covers;

  Future<LibraryRefreshResult> refreshAll() async {
    final libraryNovels = await (_db.select(
      _db.novels,
    )..where((t) => t.inLibrary.equals(true))).get();
    var ok = 0;
    var fail = 0;
    final errors = <int, String>{};
    for (var i = 0; i < libraryNovels.length; i++) {
      final novel = libraryNovels[i];
      try {
        final details = await _service.getNovelDetails(
          novel.sourceId,
          novel.url,
        );
        await _persist(novel, details);
        ok++;
      } catch (e) {
        fail++;
        errors[novel.id] = e.toString();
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
    // Stamp the refresh window even on partial failure — users still
    // want the AppBar subtitle to advance, and the next refresh will
    // pick up anything we missed.
    await _settings.stampRefreshNow();
    return LibraryRefreshResult(succeeded: ok, failed: fail, errors: errors);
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
    await upsertChapters(_db, novel.id, chapters);
  }
}

final libraryRefreshServiceProvider = FutureProvider<LibraryRefreshService>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  final service = await ref.watch(pluginServiceProvider.future);
  final settings = ref.watch(appSettingsServiceProvider);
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
  );
});
