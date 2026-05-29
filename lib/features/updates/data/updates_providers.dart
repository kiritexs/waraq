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

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
        ..where(
          db.novels.inLibrary.equals(true) & db.chapters.isRead.equals(false),
        )
        ..orderBy([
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
  }) : _db = db,
       _service = service,
       _settings = settings;

  final AppDatabase _db;
  final PluginService _service;
  final AppSettingsService _settings;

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

  /// Mirrors `NovelDetailsNotifier._persist` — same Companion semantics
  /// so user-set reading state survives across refreshes. Kept inline
  /// rather than extracted to a shared helper to limit blast radius;
  /// extract once a third caller appears.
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

    final chapters =
        (details['chapters'] as List?)?.cast<Map<String, dynamic>>() ??
        const [];
    // Single-transaction batch upsert — see NovelDetailsNotifier._persist
    // for why (one fsync instead of one-per-chapter).
    await _db.batch((b) {
      for (var i = 0; i < chapters.length; i++) {
        final c = chapters[i];
        final url = (c['url'] as String?) ?? '';
        final name = (c['name'] as String?) ?? '';
        final dateStr = c['dateUpload'] as String?;
        final date = (dateStr != null && dateStr.isNotEmpty)
            ? DateTime.tryParse(dateStr)
            : null;
        final number = c['chapterNumber'];
        final numberValue = number is num
            ? number.toDouble()
            : (number is String ? double.tryParse(number) : null);
        b.insert(
          _db.chapters,
          ChaptersCompanion.insert(
            novelId: novel.id,
            url: url,
            name: name,
            chapterNumber: Value(numberValue),
            dateUpload: Value(date),
            sourceOrder: Value(i),
          ),
          onConflict: DoUpdate(
            (old) => ChaptersCompanion(
              name: Value(name),
              chapterNumber: Value(numberValue),
              dateUpload: Value(date),
              sourceOrder: Value(i),
            ),
            target: [_db.chapters.novelId, _db.chapters.url],
          ),
        );
      }
    });
  }
}

final libraryRefreshServiceProvider = FutureProvider<LibraryRefreshService>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  final service = await ref.watch(pluginServiceProvider.future);
  final settings = ref.watch(appSettingsServiceProvider);
  return LibraryRefreshService(db: db, service: service, settings: settings);
});
