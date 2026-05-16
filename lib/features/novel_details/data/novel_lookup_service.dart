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
    final existing =
        await (_db.select(_db.novels)
              ..where((t) => t.sourceId.equals(sourceId) & t.url.equals(url))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null) return existing.id;

    return _db
        .into(_db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: sourceId,
            url: url,
            title: title,
            coverUrl: Value(coverUrl),
            dateAdded: Value(DateTime.now()),
          ),
        );
  }
}

final novelLookupServiceProvider = Provider<NovelLookupService>((ref) {
  return NovelLookupService(ref.watch(databaseProvider));
});
