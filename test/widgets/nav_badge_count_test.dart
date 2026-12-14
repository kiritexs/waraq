// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What the number on the Updates tab is counting.
//
// The badge and the Updates feed were written separately and drifted:
// the badge counted `inLibrary AND !isRead` — every unread chapter the
// user owned — while the feed listed only chapters fetched since the
// novel was added. A library of any real size therefore wore a
// permanent "99+" that pointed at a screen with nothing on it, and the
// only thing on earth that could clear it was reading every chapter of
// every novel in the library. Restoring a backup is simply when a
// library big enough to show it comes back.
//
// So the assertion that matters is not "the count is right" in
// isolation — it is that the badge and the feed can never disagree.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/updates/data/updates_providers.dart';
import 'package:novel/widgets/nav_badges.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  final addedAt = DateTime(2026, 1, 1);
  final beforeAdd = DateTime(2025, 6, 1);
  final afterAdd = DateTime(2026, 2, 1);

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        // These dates are fixed; the feed's three-month window must not
        // be measured from the real clock.
        updatesCutoffProvider.overrideWithValue(DateTime(2025)),
      ],
    );
  });
  tearDown(() {
    container.dispose();
    return db.close();
  });

  Future<int> novel(
    String url, {
    bool inLibrary = true,
    DateTime? added,
  }) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: url,
          title: url,
          inLibrary: Value(inLibrary),
          dateAddedToLibrary: Value(added ?? addedAt),
        ),
      );

  Future<void> chapter(
    int novelId,
    String url, {
    required DateTime fetched,
    bool read = false,
  }) => db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: url,
          name: url,
          dateFetch: Value(fetched),
          isRead: Value(read),
        ),
      );

  // `refresh`, not `read`: `.future` on a StreamProvider completes with
  // the FIRST emission and stays completed, so a plain re-read after a
  // database write hands back the pre-write number and any assertion
  // about a change passes or fails for the wrong reason. Refreshing
  // re-runs the query, which is the thing under test here.
  Future<int> badge() => container.refresh(unreadUpdatesCountProvider.future);

  /// The feed's UNREAD rows — read ones stay listed (dimmed), and the
  /// badge is the part still waiting to be read.
  Future<int> feed() async => (await container.refresh(
    updatesProvider.future,
  )).where((r) => !r.chapter.isRead).length;

  test('the badge counts exactly what the feed lists', () async {
    // The shape of a restored library: a long backlog the user never
    // read, plus two chapters that actually arrived afterwards.
    final n = await novel('https://x.test/a');
    for (var i = 0; i < 300; i++) {
      await chapter(n, 'https://x.test/a/old/$i', fetched: beforeAdd);
    }
    await chapter(n, 'https://x.test/a/new/1', fetched: afterAdd);
    await chapter(n, 'https://x.test/a/new/2', fetched: afterAdd);

    expect(
      await badge(),
      2,
      reason: 'the badge counted the backlog, not the updates',
    );
    expect(await badge(), await feed());
  });

  test('a backlog-only library shows NO badge at all', () async {
    // The exact report: "99+ at Updates, unremovable". With nothing on
    // the Updates screen there is no action that could remove it, so
    // the count must be zero — and zero renders nothing.
    final n = await novel('https://x.test/b');
    for (var i = 0; i < 250; i++) {
      await chapter(n, 'https://x.test/b/$i', fetched: beforeAdd);
    }

    expect(await feed(), 0);
    expect(
      await badge(),
      0,
      reason: 'a permanent badge over an empty Updates screen',
    );
  });

  test('reading a new chapter takes it off the badge', () async {
    // The badge has to be clearable by the one action the user has.
    final n = await novel('https://x.test/c');
    await chapter(n, 'https://x.test/c/1', fetched: afterAdd);
    await chapter(n, 'https://x.test/c/2', fetched: afterAdd);
    expect(await badge(), 2);

    await (db.update(db.chapters)
          ..where((t) => t.url.equals('https://x.test/c/1')))
        .write(const ChaptersCompanion(isRead: Value(true)));

    expect(await badge(), 1);
    expect(await badge(), await feed());
  });

  test('only updates after the last look at Updates count', () async {
    final n = await novel('https://x.test/seen');
    await chapter(n, 'https://x.test/seen/1', fetched: afterAdd);
    await chapter(n, 'https://x.test/seen/2', fetched: afterAdd);
    expect(await badge(), 2);

    // The user opens Updates: what is there is now seen.
    await AppSettingsService(db).markUpdatesSeen(afterAdd.add(
      const Duration(hours: 1),
    ));
    expect(await badge(), 0);

    // A chapter that arrives later is unseen again.
    await chapter(
      n,
      'https://x.test/seen/3',
      fetched: afterAdd.add(const Duration(days: 1)),
    );
    expect(await badge(), 1);
  });

  test('a novel outside the library never counts', () async {
    final n = await novel('https://x.test/d', inLibrary: false);
    await chapter(n, 'https://x.test/d/1', fetched: afterAdd);
    expect(await badge(), 0);
    expect(await badge(), await feed());
  });

  test('a chapter with no fetch date never counts', () async {
    // Restores and older rows can carry a null `dateFetch`; the feed
    // excludes them, so the badge must too.
    final n = await novel('https://x.test/e');
    await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: n,
            url: 'https://x.test/e/1',
            name: 'Ch',
          ),
        );
    expect(await badge(), await feed());
  });
}
