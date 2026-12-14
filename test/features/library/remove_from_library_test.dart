// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Regression coverage for the Library multi-select "Remove" + the
// Novel-Details in-library header.
//
// 1. Removing a novel must flip its in-library state everywhere — the
//    header reads `novelInLibraryProvider` (a live Drift stream), so it no
//    longer shows a stale "In library" from the non-autoDispose
//    `novelDetailsProvider` cache.
// 2. After such a removal you must be able to ADD the novel back. An earlier
//    fix invalidated `novelDetailsProvider` on remove, which disposed the
//    notifier and made `setInLibrary` hit its `_disposed` guard — the DB was
//    written but the UI never flipped ("refuses to add"). The live-stream
//    approach removes that invalidate, so add takes correctly.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/covers/cover_storage_service.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/library/data/library_providers.dart';
import 'package:novel/features/novel_details/data/novel_details_notifier.dart';

void main() {
  test(
    'in-library flag stays live through remove-via-select and re-add',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final id = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'https://example.test/n',
              title: 'T',
              inLibrary: const Value(true),
              // everFetched → NovelDetails build() is cache-first (no network).
              lastUpdateCheck: Value(DateTime(2024, 1, 1)),
            ),
          );

      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          // Cover storage isn't available in a plain unit test.
          coverStorageProvider.overrideWith(
            (ref) async => throw UnimplementedError(),
          ),
        ],
      );
      addTearDown(c.dispose);

      // Open the novel (keeps the cached notifier alive) + watch the live flag.
      final opened = await c.read(novelDetailsProvider(id).future);
      expect(opened.novel.inLibrary, isTrue);
      final sub = c.listen(novelInLibraryProvider(id), (_, _) {});
      addTearDown(sub.close);
      expect(await c.read(novelInLibraryProvider(id).future), isTrue);

      // Remove via the Library multi-select path.
      await c.read(removeFromLibraryProvider)({id});
      await pumpEventQueue();
      expect(
        c.read(novelInLibraryProvider(id)).valueOrNull,
        isFalse,
        reason: 'live flag reflects the removal',
      );

      // Re-add via the Novel Details toggle — must actually take.
      await c.read(novelDetailsProvider(id).notifier).setInLibrary(true);
      await pumpEventQueue();

      final row = await (db.select(
        db.novels,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(row.inLibrary, isTrue, reason: 'DB updated on re-add');
      expect(
        c.read(novelInLibraryProvider(id)).valueOrNull,
        isTrue,
        reason: 'live flag reflects the re-add',
      );
    },
  );

  test('Undo puts removed novels back exactly — the added date kept', () async {
    // Removing in selection mode now acts at once with an Undo toast.
    // Undo must not look like a fresh add: re-stamping the added date
    // would restart the Updates feed for these novels.
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final added = DateTime(2025, 3, 1);
    Future<int> novel(String url) => db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: url,
            title: url,
            inLibrary: const Value(true),
            dateAddedToLibrary: Value(added),
          ),
        );
    final a = await novel('https://example.test/a');
    final b = await novel('https://example.test/b');
    final keep = await novel('https://example.test/keep');

    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        coverStorageProvider.overrideWith(
          (ref) async => throw UnimplementedError(),
        ),
      ],
    );
    addTearDown(c.dispose);

    await c.read(removeFromLibraryProvider)({a, b});
    await c.read(restoreToLibraryProvider)({a, b});

    final rows = await db.select(db.novels).get();
    expect(
      rows.map((n) => (n.id, n.inLibrary, n.dateAddedToLibrary)),
      unorderedEquals([
        (a, true, added),
        (b, true, added),
        (keep, true, added),
      ]),
    );
  });
}
