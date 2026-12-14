// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Every network image goes through a guarded cache — and the right one.
//
// The guard is only as good as its wiring: one widget left on
// `CachedNetworkImage`'s default cache reopens the hole (this repo's
// "defined is not wired in" lesson). So these check that the image widgets
// reach the cache they should — covers and chapter images the content cache,
// plugin icons the icon cache that trusts the user's repositories — and
// that nothing in lib/ can build a network image any other way.

import 'dart:async';
import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/covers/cover_storage_service.dart';
import 'package:novel/core/network/guarded_image_cache.dart';
import 'package:novel/core/plugins/plugin_icon_storage_service.dart';
import 'package:novel/features/plugin_repos/data/plugin_icon_image_cache.dart';
import 'package:novel/widgets/guarded_network_image.dart';
import 'package:novel/widgets/novel_cover.dart';
import 'package:novel/widgets/plugin_icon.dart';

/// Records the URLs asked of it and never answers, so the widget stays on
/// its placeholder and no file or network is touched.
class _RecordingCache implements BaseCacheManager {
  final requested = <String>[];

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    requested.add(url);
    return StreamController<FileResponse>().stream;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('the image widgets reach the right cache', () {
    late _RecordingCache content;
    late _RecordingCache icons;

    setUp(() {
      content = _RecordingCache();
      icons = _RecordingCache();
    });

    Future<void> pump(WidgetTester tester, Widget child) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            contentImageCacheProvider.overrideWithValue(content),
            pluginIconImageCacheProvider.overrideWithValue(icons),
            // Still loading: no copy on disk, so the widgets take the
            // network path — the one under test.
            coverStorageProvider.overrideWith(
              (ref) => Completer<CoverStorageService>().future,
            ),
            pluginIconStorageProvider.overrideWith(
              (ref) => Completer<PluginIconStorageService>().future,
            ),
          ],
          child: MaterialApp(home: Scaffold(body: child)),
        ),
      );
      await tester.pump();
    }

    testWidgets('a cover → the content cache', (tester) async {
      await pump(
        tester,
        const SizedBox(
          width: 100,
          height: 150,
          child: NovelCover(coverUrl: 'https://covers.example.com/a.jpg'),
        ),
      );
      expect(content.requested, ['https://covers.example.com/a.jpg']);
      expect(icons.requested, isEmpty);
    });

    testWidgets('a plugin icon → the icon cache', (tester) async {
      await pump(
        tester,
        const PluginIcon(url: 'http://192.168.1.10:8080/icons/a.png'),
      );
      expect(icons.requested, ['http://192.168.1.10:8080/icons/a.png']);
      expect(
        content.requested,
        isEmpty,
        reason: 'an icon went through the cache that trusts no repository',
      );
    });

    testWidgets('GuardedNetworkImage defaults to the content cache', (
      tester,
    ) async {
      await pump(
        tester,
        const GuardedNetworkImage(url: 'https://chapters.example.com/1.png'),
      );
      expect(content.requested, ['https://chapters.example.com/1.png']);
      expect(icons.requested, isEmpty);
    });
  });

  test('nothing in lib/ builds a network image outside GuardedNetworkImage', () {
    // `\b` so GuardedNetworkImage / _LocalOrNetworkImage don't match.
    final unguarded = RegExp(
      r'\bCachedNetworkImage(Provider)?\s*\(|\bImage\.network\s*\(|\bNetworkImage\s*\(',
    );
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final path = file.path.replaceAll(r'\', '/');
      if (path == 'lib/widgets/guarded_network_image.dart') continue;
      // Verification spikes are not part of the app.
      if (path.startsWith('lib/spike/')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trimLeft();
        if (line.startsWith('//') || line.startsWith('*')) continue;
        if (unguarded.hasMatch(line)) offenders.add('$path:${i + 1}: $line');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'network images must use GuardedNetworkImage, or they bypass the '
          'SSRF guard:\n${offenders.join('\n')}',
    );
  });
}
