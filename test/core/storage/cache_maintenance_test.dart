// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// "Clear cache" has to be safe to press.
//
// The whole point of the Settings row is that it costs the user nothing:
// it drops what the app can rebuild by itself and touches nothing that
// it cannot. These tests pin that promise from both sides — what it
// clears, and what it must leave alone.

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/cloudflare/cloudflare_store.dart';
import 'package:novel/core/storage/cache_maintenance.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records whether the on-disk image cache was emptied, and can fail on
/// demand. Only `emptyCache` is exercised.
class _FakeImageCache implements BaseCacheManager {
  _FakeImageCache({this.throws = false});

  final bool throws;
  int emptied = 0;

  @override
  Future<void> emptyCache() async {
    emptied++;
    if (throws) throw StateError('disk unavailable');
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Never completes — enough to occupy a slot in the live image cache,
/// which is what `clear()` / `clearLiveImages()` have to release.
class _StubCompleter extends ImageStreamCompleter {}

void main() {
  // `PaintingBinding.instance` needs a binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => PaintingBinding.instance.imageCache.clear());

  test('empties the on-disk image cache', () async {
    final disk = _FakeImageCache();
    final maintenance = CacheMaintenance(
      cookieJar: CookieJar(),
      imageCaches: [disk],
    );

    final outcome = await maintenance.clearRegenerableCaches();

    expect(outcome.ok, isTrue);
    expect(disk.emptied, 1);
  });

  test('also drops images already decoded in memory', () async {
    // Without this the clear is invisible until the app restarts: the
    // files go, but the bitmaps the user is looking at keep painting.
    final cache = PaintingBinding.instance.imageCache;
    cache.putIfAbsent('cover', () => _StubCompleter());
    expect(cache.pendingImageCount, 1, reason: 'seeded the in-memory cache');

    await CacheMaintenance(
      cookieJar: CookieJar(),
      imageCaches: [_FakeImageCache()],
    ).clearRegenerableCaches();

    expect(cache.pendingImageCount, 0);
  });

  test('does NOT sign the user out of any source', () async {
    // The guarantee that makes the row safe to press without a confirm
    // dialog. Cookies have their own button, with its own warning.
    final jar = CookieJar();
    final uri = Uri.parse('https://kolnovel.com/');
    await jar.saveFromResponse(uri, [Cookie('session', 'keep-me')]);

    await CacheMaintenance(
      cookieJar: jar,
      imageCaches: [_FakeImageCache()],
    ).clearRegenerableCaches();

    final survived = await jar.loadForRequest(uri);
    expect(survived.map((c) => c.name), contains('session'));
  });

  test('Clear cookies also forgets the User-Agents pinned to them', () async {
    // A pinned UA with no cookie marked the host "solved" when it was not.
    SharedPreferences.setMockInitialValues({});
    CloudflareStore.instance.resetForTest();
    addTearDown(CloudflareStore.instance.resetForTest);
    final jar = CookieJar();
    final uri = Uri.parse('https://chikari.moe/');
    await jar.saveFromResponse(uri, [Cookie('cf_clearance', 'x')]);
    await CloudflareStore.instance.save('chikari.moe', 'Mozilla/5.0 Test');

    final outcome = await CacheMaintenance(
      cookieJar: jar,
      imageCaches: [_FakeImageCache()],
    ).clearCookies();

    expect(outcome.ok, isTrue);
    expect(await jar.loadForRequest(uri), isEmpty);
    expect(CloudflareStore.instance.isSolved('chikari.moe'), isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().where((k) => k.startsWith('cf_ua::')), isEmpty);
  });

  test('empties every cache it is given, even after one fails', () async {
    // Covers, chapter images and plugin icons now live in separate caches;
    // one that cannot be emptied must not keep the others full.
    final first = _FakeImageCache(throws: true);
    final second = _FakeImageCache();
    final third = _FakeImageCache();

    final outcome = await CacheMaintenance(
      cookieJar: CookieJar(),
      imageCaches: [first, second, third],
    ).clearRegenerableCaches();

    expect(second.emptied, 1);
    expect(third.emptied, 1);
    expect(outcome.ok, isFalse, reason: 'one cache failed, so it says so');
  });

  test('a failing disk cache still frees memory, and says it failed', () async {
    final cache = PaintingBinding.instance.imageCache;
    cache.putIfAbsent('cover', () => _StubCompleter());

    final outcome = await CacheMaintenance(
      cookieJar: CookieJar(),
      imageCaches: [_FakeImageCache(throws: true)],
    ).clearRegenerableCaches();

    expect(outcome.ok, isFalse);
    expect(outcome.error, isNotNull);
    // The two halves are independent — one failing must not strand the
    // other.
    expect(cache.pendingImageCount, 0);
  });
}
