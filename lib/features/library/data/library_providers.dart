// Riverpod providers for the Library tab — Phase 4.4.
//
// Streams `novels` rows where `inLibrary = true`. Drift's `watch()`
// auto-updates the stream when the table changes, so when the user
// toggles "Add to library" on a Novel Details screen the Library tab
// reflects it without an explicit refresh.
//
// Sort: alphabetical by title for now. ARCHITECTURE.md §18.7 specs a
// per-category sort sheet (title / last read / last update / date added /
// unread / total chapters). That polish lands in a Library iteration —
// not blocking the MVP shipping the grid view.

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

final libraryNovelsProvider = StreamProvider<List<NovelEntity>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.novels)
        ..where((t) => t.inLibrary.equals(true))
        ..orderBy([(t) => OrderingTerm.asc(t.title)]))
      .watch();
});
