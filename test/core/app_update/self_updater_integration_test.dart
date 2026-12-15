// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Waraq's updater against the real app_self_update package: a local server
// shaped like GitHub's (the release list and the downloads), releases
// signed with throwaway keys the way the owner signs real ones, and only
// the last step — running the installer — replaced. What must never break:
// a signed release is found, downloaded and checked; a tampered file, a
// file of another size, a release signed by another key and an unsigned
// release are all refused before anything runs.

import 'dart:convert';
import 'dart:io';

import 'package:app_self_update/app_self_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/app_update/self_updater.dart';
import 'package:novel/core/app_update/update_test_server.dart';

class _Installer implements UpdateInstaller {
  final installed = <List<int>>[];

  @override
  Future<InstallReadiness> readiness() async => const InstallReady();

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<InstallStart> install(
    File file,
    UpdateFile entry, {
    InstallMode mode = InstallMode.now,
  }) async {
    installed.add(await file.readAsBytes());
    return InstallStart.started;
  }

  @override
  Future<bool> reopenPending() async => false;

  @override
  Stream<InstallResult> get results => const Stream.empty();

  @override
  Future<void> confirmStarted() async {}
}

/// GitHub, played locally: `releases` is the list; `files` maps a download
/// name to its bytes.
class _GitHub {
  late HttpServer server;
  var releases = <Map<String, Object?>>[];
  var files = <String, List<int>>{};

  Uri get address => Uri.parse('http://127.0.0.1:${server.port}');

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final path = Uri.decodeComponent(req.uri.path);
      final res = req.response;
      if (path == '/api.github.com/repos/kiritexs/waraq/releases') {
        res.headers.contentType = ContentType.json;
        res.write(jsonEncode(releases));
      } else if (RegExp(
            r'^/github\.com/kiritexs/waraq/releases/download/[^/]+/(.+)$',
          ).firstMatch(path)
          case final m?) {
        final body = files[m[1]];
        if (body == null) {
          res.statusCode = 404;
        } else {
          res.contentLength = body.length;
          res.add(body);
        }
      } else {
        res.statusCode = 404;
      }
      await res.close();
    });
  }
}

void main() {
  late Directory tmp;
  late _GitHub github;
  late SigningKey ownerKey;
  late String ownerPublic;
  late _Installer installer;
  final setup = List<int>.generate(4096, (i) => (i * 7) % 256);
  const setupName = 'Waraq-Setup-0.2.0.2.exe';

  /// Publishes v0.2.0 with [bytes] under the setup's name, its
  /// release.json signed with [key] (none when null).
  Future<void> publish({List<int>? bytes, SigningKey? key}) async {
    final served = bytes ?? setup;
    final assets = <Map<String, Object?>>[
      {
        'name': setupName,
        'browser_download_url':
            'https://github.com/kiritexs/waraq/releases/download/v0.2.0/$setupName',
        'size': served.length,
      },
    ];
    github.files = {setupName: served};
    if (key != null) {
      // Signed over the REAL setup, as the owner signs the file they built.
      final signedFile = File('${tmp.path}/$setupName')
        ..writeAsBytesSync(setup);
      final entry = await signFile(
        key: key,
        message: appReleaseMessage('waraq'),
        target: 'windows-x64',
        version: '0.2.0',
        file: signedFile,
      );
      final manifest = utf8.encode(
        jsonEncode(ReleaseManifest(files: {'windows-x64': entry}).toJson()),
      );
      github.files['release.json'] = manifest;
      assets.add({
        'name': 'release.json',
        'browser_download_url':
            'https://github.com/kiritexs/waraq/releases/download/v0.2.0/release.json',
        'size': manifest.length,
      });
    }
    github.releases = [
      {
        'tag_name': 'v0.2.0',
        'draft': false,
        'prerelease': false,
        'html_url': 'https://github.com/kiritexs/waraq/releases/tag/v0.2.0',
        'body': 'Test release 0.2.0.',
        'assets': assets,
      },
    ];
  }

  SelfUpdater updater() => SelfUpdater(
    quit: () async {},
    publicKeys: [ownerPublic],
    clientFactory: testServerClientFactory(github.address),
    version: () async => '0.1.0',
    folder: Directory('${tmp.path}/updates'),
    installer: installer,
  );

  setUpAll(() async {
    ownerKey = await SigningKey.generate();
    ownerPublic = await ownerKey.publicKey();
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('waraq_update_');
    github = _GitHub();
    await github.start();
    installer = _Installer();
  });

  tearDown(() async {
    await github.server.close(force: true);
    await tmp.delete(recursive: true);
  });

  test(
    'a signed newer release is found, downloaded, checked and installed',
    () async {
      await publish(key: ownerKey);
      final u = updater();
      final choice = await u.check();
      expect(choice?.release.version, '0.2.0');
      expect(choice?.file.target, 'windows-x64');
      final start = await u.update(choice!);
      expect(start, InstallStart.started);
      expect(installer.installed.single, setup);
    },
  );

  test('a file changed in transit is refused at its SHA-256', () async {
    final tampered = List<int>.of(setup)..[100] ^= 0xff;
    await publish(key: ownerKey, bytes: tampered);
    final u = updater();
    final choice = await u.check();
    await expectLater(
      u.update(choice!),
      throwsA(
        isA<UpdateFailure>().having(
          (f) => f.stage,
          'stage',
          UpdateStage.sha256,
        ),
      ),
    );
    expect(installer.installed, isEmpty);
  });

  test('a file of another size is refused before it runs', () async {
    await publish(key: ownerKey, bytes: [...setup, 1, 2, 3]);
    final u = updater();
    final choice = await u.check();
    await expectLater(u.update(choice!), throwsA(isA<UpdateFailure>()));
    expect(installer.installed, isEmpty);
  });

  test(
    'a release signed by another key is passed over, never offered',
    () async {
      await publish(key: await SigningKey.generate());
      final u = updater();
      expect(await u.check(), isNull);
      expect(u.unverifiedVersion, '0.2.0');
      expect(installer.installed, isEmpty);
    },
  );

  test('an unsigned release (no release.json) is not offered', () async {
    await publish();
    expect(await updater().check(), isNull);
  });

  test('the running version or an older one is not offered', () async {
    await publish(key: ownerKey);
    final same = SelfUpdater(
      quit: () async {},
      publicKeys: [ownerPublic],
      clientFactory: testServerClientFactory(github.address),
      version: () async => '0.2.0',
      folder: Directory('${tmp.path}/updates'),
      installer: installer,
    );
    expect(await same.check(), isNull);
  });

  test('GitHub out of reach is a check failure, not "up to date"', () async {
    final u = updater(); // its address taken while the server is up
    await github.server.close(force: true);
    await expectLater(
      u.check(),
      throwsA(
        isA<UpdateFailure>().having((f) => f.stage, 'stage', UpdateStage.check),
      ),
    );
    github = _GitHub();
    await github.start();
  });
}
