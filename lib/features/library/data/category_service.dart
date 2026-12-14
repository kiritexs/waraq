// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Library categories service — CRUD + novel↔category mapping.
//
// Categories are user-defined library tabs ("Reading", "Plan to read",
// "Finished"…). Stored in the `categories` table; the many-to-many
// link to novels lives in `novel_categories`. Cascading FK deletes
// mean removing a category sweeps its links cleanly.

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

class CategoryService {
  CategoryService(this._db);

  final AppDatabase _db;

  Stream<List<CategoryEntity>> watchAll() {
    return (_db.select(_db.categories)..orderBy([
          (t) => OrderingTerm.asc(t.sortOrder),
          (t) => OrderingTerm.asc(t.id),
        ]))
        .watch();
  }

  Future<int> add(String name) async {
    final maxSort =
        await (_db.selectOnly(_db.categories)
              ..addColumns([_db.categories.sortOrder.max()]))
            .map((row) => row.read(_db.categories.sortOrder.max()) ?? -1)
            .getSingleOrNull();
    return _db
        .into(_db.categories)
        .insert(
          CategoriesCompanion.insert(
            name: name,
            sortOrder: Value((maxSort ?? -1) + 1),
          ),
        );
  }

  Future<void> rename(int id, String name) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      CategoriesCompanion(name: Value(name)),
    );
  }

  Future<void> remove(int id) async {
    await (_db.delete(_db.categories)..where((t) => t.id.equals(id))).go();
  }

  Future<void> reorder(List<int> newOrderIds) async {
    await _db.transaction(() async {
      for (var i = 0; i < newOrderIds.length; i++) {
        await (_db.update(_db.categories)
              ..where((t) => t.id.equals(newOrderIds[i])))
            .write(CategoriesCompanion(sortOrder: Value(i)));
      }
    });
  }

  // ─── Novel ↔ category mapping ────────────────────────────────────

  Stream<List<int>> watchNovelIdsInCategory(int categoryId) {
    final query = _db.select(_db.novelCategories)
      ..where((t) => t.categoryId.equals(categoryId));
    return query.watch().map((rows) => rows.map((r) => r.novelId).toList());
  }

  Stream<Map<int, Set<int>>> watchNovelCategories() {
    return _db.select(_db.novelCategories).watch().map((rows) {
      final map = <int, Set<int>>{};
      for (final r in rows) {
        map.putIfAbsent(r.novelId, () => <int>{}).add(r.categoryId);
      }
      return map;
    });
  }

  /// Assigns [novelIds] to [categoryId] (no-op for already-mapped pairs).
  Future<void> assign({
    required Set<int> novelIds,
    required int categoryId,
  }) async {
    await _db.batch((b) {
      for (final id in novelIds) {
        b.insert(
          _db.novelCategories,
          NovelCategoriesCompanion.insert(novelId: id, categoryId: categoryId),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  /// Removes [novelIds] from [categoryId].
  Future<void> unassign({
    required Set<int> novelIds,
    required int categoryId,
  }) async {
    if (novelIds.isEmpty) return;
    await (_db.delete(_db.novelCategories)..where(
          (t) => t.categoryId.equals(categoryId) & t.novelId.isIn(novelIds),
        ))
        .go();
  }

  /// Replaces a single novel's categories with [categoryIds]
  /// transactionally — deletes all current rows, inserts new ones.
  Future<void> setNovelCategories({
    required int novelId,
    required Set<int> categoryIds,
  }) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.novelCategories,
      )..where((t) => t.novelId.equals(novelId))).go();
      for (final cid in categoryIds) {
        await _db
            .into(_db.novelCategories)
            .insert(
              NovelCategoriesCompanion.insert(
                novelId: novelId,
                categoryId: cid,
              ),
            );
      }
    });
  }
}

final categoryServiceProvider = Provider<CategoryService>((ref) {
  return CategoryService(ref.watch(databaseProvider));
});

final categoriesProvider = StreamProvider<List<CategoryEntity>>((ref) {
  return ref.watch(categoryServiceProvider).watchAll();
});

/// `novelId → set of categoryIds`. Used by Library to filter by tab
/// and by multi-select to know what category memberships to display.
final novelCategoriesProvider = StreamProvider<Map<int, Set<int>>>((ref) {
  return ref.watch(categoryServiceProvider).watchNovelCategories();
});
