// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The in-app browser's Windows profile: moved out of the exe's folder,
// wiped by deleting its folder, finished at the next start when in use.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/features/webview/data/web_view_profile.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late String exe;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('waraq_profile_');
    final bin = await Directory(p.join(root.path, 'bin')).create();
    exe = p.join(bin.path, 'waraq.exe');
  });
  tearDown(() => root.delete(recursive: true));

  Directory profile() => Directory(p.join(root.path, kWebViewProfileDirName));
  File marker() => File(p.join(root.path, kWebViewProfileDeleteMarker));

  test('the old profile next to the exe is deleted at start', () async {
    final old = await Directory(
      '$exe.WebView2/EBWebView',
    ).create(recursive: true);
    await File(p.join(old.path, 'Cookies')).writeAsString('x');
    await cleanUpWebViewProfiles(appDataRoot: root, executable: exe);
    expect(await Directory('$exe.WebView2').exists(), isFalse);
  });

  test('a wipe deletes the whole profile', () async {
    await Directory(
      p.join(profile().path, 'EBWebView/Default'),
    ).create(recursive: true);
    final wipe = await wipeWebViewProfileIn(root);
    expect(wipe, WebViewProfileWipe.done);
    expect(await profile().exists(), isFalse);
    expect(await marker().exists(), isFalse);
  });

  test('a delete left pending finishes at the next start', () async {
    await profile().create();
    await marker().writeAsString('pending');
    await cleanUpWebViewProfiles(appDataRoot: root, executable: exe);
    expect(await profile().exists(), isFalse);
    expect(await marker().exists(), isFalse);
  });

  test(
    'a profile still in use is left for the next start',
    () async {
      // Windows cannot delete an open file — the stand-in for WebView2's
      // processes still holding the folder.
      final held = File(p.join(profile().path, 'held'));
      await held.create(recursive: true);
      final handle = await held.open(mode: FileMode.append);
      try {
        final wipe = await wipeWebViewProfileIn(
          root,
          retryFor: const Duration(milliseconds: 500),
        );
        expect(wipe, WebViewProfileWipe.atNextStart);
        expect(await marker().exists(), isTrue);
      } finally {
        await handle.close();
      }
    },
    skip: Platform.isWindows
        ? false
        : 'only Windows refuses to delete an open file',
  );

  test('size counts every file under the profile', () async {
    final f = File(p.join(profile().path, 'a/b.bin'));
    await f.create(recursive: true);
    await f.writeAsBytes(List.filled(1500, 1));
    expect(await folderSize(profile()), 1500);
    expect(await folderSize(Directory(p.join(root.path, 'none'))), 0);
  });

  test('no browser or cookie call skips the shared profile', () {
    // A call without it starts a second WebView2 environment at the
    // default folder — next to the exe, the hidden browser whose cookie
    // reads came back empty.
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (RegExp(r'CookieManager\.instance\(\s*\)').hasMatch(src) ||
          (RegExp(r'\b(Headless)?InAppWebView\(').hasMatch(src) &&
              !src.contains('webViewEnvironment:'))) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });

  group('the shared environment', () {
    tearDown(() {
      debugCreateWebViewEnvironment = null;
      debugResetWebViewEnvironment();
    });

    test('a failed start is not kept: the next call tries again', () async {
      var calls = 0;
      debugResetWebViewEnvironment();
      debugCreateWebViewEnvironment = () async {
        calls++;
        if (calls == 1) throw const FileSystemException('locked');
        return null;
      };
      await expectLater(
        webViewEnvironment(),
        throwsA(isA<FileSystemException>()),
      );
      expect(await webViewEnvironment(), isNull);
      expect(calls, 2);
      // And once it started, it is shared, not made again.
      await webViewEnvironment();
      expect(calls, 2);
    });
  });
}
