// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Shared chapter persistence — used by both NovelDetailsNotifier and
// LibraryRefreshService so the upsert + prune logic lives in ONE place
// (previously duplicated verbatim in two `_persist` methods that had
// already started to drift).
//
// Two responsibilities:
//   1. Upsert the source's chapter list by `(novelId, url)`, preserving
//      user-set reading state — `isRead` / `isBookmarked` /
//      `scrollPosition` / `lastReadAt` are deliberately absent from the
//      update set, so a re-fetch never clobbers them.
//   2. Prune chapters that vanished from the source — but ONLY untouched
//      ones. A chapter the user has read, bookmarked, started, or
//      downloaded is never deleted (cascade would also remove its
//      download row and orphan the file on disk). Guarded on a non-empty
//      fetch so a transient empty/failed response can't wipe the list.

import 'package:drift/drift.dart';

import '../utils/chapter_number.dart';
import 'database.dart';

/// Upserts [rawChapters] for [novelId] then prunes vanished, untouched
/// chapters. Each raw chapter is a plugin-shaped map:
/// `{url, name, chapterNumber?, dateUpload?}`.
///
/// [novelTitle] is only used to derive a chapter number when the plugin
/// didn't supply one — see [parseChapterNumber], which strips the series
/// name out of the chapter name before looking for digits.
Future<void> upsertChapters(
  AppDatabase db,
  int novelId,
  List<Map<String, dynamic>> rawChapters, {
  String novelTitle = '',
}) async {
  // Single-transaction batch upsert — one fsync instead of one per
  // chapter (a per-chapter awaited insert was a real freeze source on
  // thousand-chapter novels). `sourceOrder` is the list index, so it's
  // refreshed on every fetch and stays a clean 0..N-1 order.
  final now = DateTime.now();
  await db.batch((b) {
    for (var i = 0; i < rawChapters.length; i++) {
      final c = rawChapters[i];
      final url = (c['url'] as String?) ?? '';
      final name = (c['name'] as String?) ?? '';
      final dateStr = c['dateUpload'] as String?;
      final date = (dateStr != null && dateStr.isNotEmpty)
          ? DateTime.tryParse(dateStr)
          : null;
      final number = c['chapterNumber'];
      final reported = number is num
          ? number.toDouble()
          : (number is String ? double.tryParse(number) : null);
      // Most sites don't expose a number separately from the title, so
      // most plugins report none. Derive one from the name rather than
      // leaving it null — an unnumbered chapter can't be sorted by
      // number, can't anchor "mark previous as read", and can't be
      // de-duplicated. `null` when even the heuristic finds nothing, so
      // "unnumbered" stays distinguishable from "chapter zero".
      final derived = parseChapterNumber(novelTitle, name, known: reported);
      final numberValue = derived == kUnknownChapterNumber ? null : derived;
      b.insert(
        db.chapters,
        ChaptersCompanion.insert(
          novelId: novelId,
          url: url,
          name: name,
          chapterNumber: Value(numberValue),
          dateUpload: Value(date),
          sourceOrder: Value(i),
          // `dateFetch` is set on INSERT only — the DoUpdate below
          // deliberately omits it so a chapter keeps its original
          // first-seen time across re-fetches. This is what lets the
          // Updates feed tell a genuinely-new chapter from the backlog.
          dateFetch: Value(now),
        ),
        onConflict: DoUpdate(
          (old) => ChaptersCompanion(
            name: Value(name),
            chapterNumber: Value(numberValue),
            dateUpload: Value(date),
            sourceOrder: Value(i),
          ),
          target: [db.chapters.novelId, db.chapters.url],
        ),
      );
    }
  });

  if (rawChapters.isEmpty) return;

  // ── Prune vanished, untouched chapters ──
  final keepUrls = <String>{
    for (final c in rawChapters)
      if ((c['url'] as String?)?.isNotEmpty ?? false) c['url'] as String,
  };

  final existing =
      await (db.selectOnly(db.chapters)
            ..addColumns([
              db.chapters.id,
              db.chapters.url,
              db.chapters.isRead,
              db.chapters.isBookmarked,
              db.chapters.scrollPosition,
            ])
            ..where(db.chapters.novelId.equals(novelId)))
          .get();

  final pruneIds = <int>[];
  for (final row in existing) {
    final url = row.read(db.chapters.url);
    if (url == null || keepUrls.contains(url)) continue;
    final isRead = row.read(db.chapters.isRead) ?? false;
    final isBookmarked = row.read(db.chapters.isBookmarked) ?? false;
    final scroll = row.read(db.chapters.scrollPosition) ?? 0.0;
    if (isRead || isBookmarked || scroll > 0.0) continue;
    pruneIds.add(row.read(db.chapters.id)!);
  }
  if (pruneIds.isEmpty) return;

  // Don't prune a chapter that has a download row — deleting it would
  // cascade away the download record and orphan the file on disk.
  final downloaded =
      await (db.selectOnly(db.downloads)
            ..addColumns([db.downloads.chapterId])
            ..where(db.downloads.chapterId.isIn(pruneIds)))
          .get();
  final downloadedIds = {
    for (final r in downloaded) r.read(db.downloads.chapterId),
  };
  final finalPrune = pruneIds
      .where((id) => !downloadedIds.contains(id))
      .toList();
  if (finalPrune.isEmpty) return;

  await (db.delete(db.chapters)..where((c) => c.id.isIn(finalPrune))).go();
}

/// Marks [chapterIds] read or unread — the one write behind every "Mark
/// as read" in the app (Novel Details, Updates).
///
/// Read stamps `lastReadAt`; unread clears it AND the reading progress —
/// the scroll fraction and the saved paragraph the reader resumes from —
/// so a re-read starts from the top. No `history_entries` row: marking
/// from a list is not the same signal as opening a chapter in the reader.
Future<void> markChaptersRead(
  AppDatabase db,
  Iterable<int> chapterIds,
  bool isRead,
) async {
  final ids = chapterIds.toList(growable: false);
  if (ids.isEmpty) return;
  await db.transaction(() async {
    await (db.update(db.chapters)..where((t) => t.id.isIn(ids))).write(
      ChaptersCompanion(
        isRead: Value(isRead),
        lastReadAt: isRead ? Value(DateTime.now()) : const Value(null),
        // Marking read leaves the progress untouched (absent).
        scrollPosition: isRead ? const Value.absent() : const Value(0),
      ),
    );
    if (!isRead) {
      await (db.delete(
        db.readingPositions,
      )..where((t) => t.chapterId.isIn(ids))).go();
    }
  });
}

/// Bookmarks or un-bookmarks [chapterIds].
Future<void> markChaptersBookmarked(
  AppDatabase db,
  Iterable<int> chapterIds,
  bool isBookmarked,
) async {
  final ids = chapterIds.toList(growable: false);
  if (ids.isEmpty) return;
  await (db.update(db.chapters)..where((t) => t.id.isIn(ids))).write(
    ChaptersCompanion(isBookmarked: Value(isBookmarked)),
  );
}
