// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// `NovelLookupService` — find-or-create a `novels` row by (sourceId, url)
// and return its integer id, so the Source Detail screen can navigate
// to `/novel/:novelId` with a stable identifier.
//
// This implements the **Tachiyomi pattern**: novels exist in DB the
// moment a user taps a card, even before they "Add to library". The row
// has `inLibrary = false` until the user explicitly toggles it. Library
// scoping is done by filtering on `inLibrary == true`, not by row
// presence.
//
// Trade-off documented: peek-browsed novels accumulate as `inLibrary=false`
// rows. Rows are tiny (~200 bytes) and local-only, so this is fine for
// v1. Periodic GC of un-libraried novels older than N days can land in
// Phase 6.5 or 7 if storage growth becomes an issue.

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

class NovelLookupService {
  NovelLookupService(this._db);

  final AppDatabase _db;

  /// Returns the int id of the novel row matching `(sourceId, url)`,
  /// creating a stub row if none exists. Stub rows carry just the
  /// minimum data we got from the source's list call — full details
  /// arrive later when `NovelDetailsScreen` calls `getNovelDetails`.
  Future<int> findOrCreate({
    required String sourceId,
    required String url,
    required String title,
    String? coverUrl,
  }) async {
    // insertOrIgnore is atomic — a concurrent double-tap (or a refresh
    // racing a manual open) can't both see "no row" and both insert,
    // which used to throw on the {sourceId,url} unique constraint. On a
    // conflict the insert is a no-op (we keep the existing row's data,
    // matching the old find-first behaviour); the SELECT then always
    // resolves the id.
    await _db
        .into(_db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: sourceId,
            url: url,
            title: title,
            coverUrl: Value(coverUrl),
            dateAdded: Value(DateTime.now()),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    final row =
        await (_db.select(_db.novels)
              ..where((t) => t.sourceId.equals(sourceId) & t.url.equals(url))
              ..limit(1))
            .getSingle();
    return row.id;
  }

  /// Library novels whose title is [title] once both are normalised
  /// ([normalizeNovelTitle]), other than [excludeId] — the same story
  /// saved from another source, or from an older address of this one.
  /// Most recently read or added first.
  Future<List<NovelEntity>> libraryNovelsTitled(
    String title, {
    required int excludeId,
  }) async {
    final key = normalizeNovelTitle(title);
    if (key.isEmpty) return const [];
    final library =
        await (_db.select(_db.novels)..where(
              (t) => t.inLibrary.equals(true) & t.id.equals(excludeId).not(),
            ))
            .get();
    final same = [
      for (final n in library)
        if (normalizeNovelTitle(n.title) == key) n,
    ];
    DateTime rank(NovelEntity n) =>
        n.dateAddedToLibrary ?? n.dateAdded ?? DateTime(1970);
    same.sort((a, b) => rank(b).compareTo(rank(a)));
    return same;
  }
}

/// A title reduced to what makes two copies of the same novel equal:
/// case, spacing, and the many ways an apostrophe or quote arrives — a
/// typed ' or ’, or an HTML entity a source left undecoded
/// ("An Extra&#8217;s POV").
String normalizeNovelTitle(String title) {
  var s = title
      .replaceAll(
        RegExp(r'&#0*8217;|&#0*8216;|&#0*39;|&rsquo;|&lsquo;|&apos;'),
        "'",
      )
      .replaceAll(RegExp(r'&#0*822[01];|&rdquo;|&ldquo;|&quot;'), '"')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp('[\u2018\u2019\u02BC`]'), "'")
      .replaceAll(RegExp('[\u201C\u201D]'), '"');
  s = s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

final novelLookupServiceProvider = Provider<NovelLookupService>((ref) {
  return NovelLookupService(ref.watch(databaseProvider));
});
