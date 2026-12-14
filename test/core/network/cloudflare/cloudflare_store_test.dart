// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// CloudflareStore — per-host User-Agent pin lifecycle + persistence.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/cloudflare_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CloudflareStore.instance.resetForTest();
  });
  tearDown(() => CloudflareStore.instance.resetForTest());

  test('save → readable + isSolved, host case-insensitive', () async {
    await CloudflareStore.instance.save('Protected.TEST', 'UA/1.0');
    expect(CloudflareStore.instance.userAgentFor('protected.test'), 'UA/1.0');
    expect(CloudflareStore.instance.isSolved('PROTECTED.test'), isTrue);
  });

  test('un-saved host is unsolved', () {
    expect(CloudflareStore.instance.userAgentFor('open.test'), isNull);
    expect(CloudflareStore.instance.isSolved('open.test'), isFalse);
  });

  test('forget removes the pin', () async {
    await CloudflareStore.instance.save('x.test', 'UA');
    await CloudflareStore.instance.forget('x.test');
    expect(CloudflareStore.instance.isSolved('x.test'), isFalse);
  });

  test('save persists to SharedPreferences', () async {
    await CloudflareStore.instance.save('persist.test', 'UA/9');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cf_ua::persist.test'), 'UA/9');
  });

  test('hydrate loads persisted pins from prefs', () async {
    SharedPreferences.setMockInitialValues({
      'cf_ua::hydrated.test': 'StoredUA/2',
      'unrelated_key': 'ignore-me',
    });
    CloudflareStore.instance.resetForTest();
    await CloudflareStore.instance.hydrate();
    expect(
      CloudflareStore.instance.userAgentFor('hydrated.test'),
      'StoredUA/2',
    );
    // Non-prefixed keys are not treated as pins.
    expect(CloudflareStore.instance.isSolved('unrelated_key'), isFalse);
  });

  test('revision notifier ticks on save + forget', () async {
    final before = CloudflareStore.instance.revision.value;
    await CloudflareStore.instance.save('r.test', 'UA');
    expect(CloudflareStore.instance.revision.value, greaterThan(before));
    final mid = CloudflareStore.instance.revision.value;
    await CloudflareStore.instance.forget('r.test');
    expect(CloudflareStore.instance.revision.value, greaterThan(mid));
  });
}
