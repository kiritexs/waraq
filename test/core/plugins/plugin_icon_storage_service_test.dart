// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// PluginIconStorageService — persistence + gallery-exclusion contract.
//
// Mirrors cover_storage_service_test but keyed by the plugin's STRING id,
// so it also pins the sha1-hashed, filesystem-safe filename scheme.
//
// Pins:
//   - init creates the `.nomedia` marker (gallery exclusion layer 2)
//   - icons are saved EXTENSIONLESS, named by sha1(id) (layer 3 + safe key)
//   - ids containing filesystem-illegal chars are handled
//   - skip-when-exists vs overwrite semantics
//   - removeIcon deletes file + index entry
//   - SSRF-blocked / empty bodies are refused
//   - init re-indexes existing files (icons survive restarts)

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/plugins/plugin_icon_storage_service.dart';

/// Dio whose every request resolves with [bytes] — no network.
Dio _fakeDio(List<int> bytes) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(requestOptions: options, statusCode: 200, data: bytes),
      ),
    ),
  );
  return dio;
}

const _pngBytes = [0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4];

/// The service's private filename scheme, recomputed here to assert it.
String _key(String id) => sha1.convert(utf8.encode(id)).toString();

void main() {
  late Directory tempDir;

  Future<PluginIconStorageService> makeService(Dio dio) async {
    final service = PluginIconStorageService(
      dio: dio,
      directoryProvider: () async => tempDir,
    );
    await service.init();
    return service;
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('plugin_icons_test');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('init creates the .nomedia gallery-exclusion marker', () async {
    await makeService(_fakeDio(_pngBytes));
    expect(File(p.join(tempDir.path, '.nomedia')).existsSync(), isTrue);
  });

  test('saveIcon writes an EXTENSIONLESS file named by sha1(id)', () async {
    final service = await makeService(_fakeDio(_pngBytes));
    const id = 'com.example.source';
    await service.saveIcon(id: id, iconUrl: 'https://example.test/icon.png');
    final file = File(p.join(tempDir.path, _key(id)));
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), _pngBytes);
    expect(service.hasIcon(id), isTrue);
    expect(service.localPathFor(id), file.path);
    // Filename is a 40-char sha1 hex digest with no extension.
    expect(p.basename(file.path).length, 40);
    expect(p.basename(file.path).contains('.'), isFalse);
  });

  test('ids with filesystem-illegal chars are hashed to a safe name', () async {
    final service = await makeService(_fakeDio(_pngBytes));
    const id = 'weird/id: with spaces & slashes';
    await service.saveIcon(id: id, iconUrl: 'https://example.test/x.png');
    expect(service.hasIcon(id), isTrue);
    // The raw id's slashes/colon never reach the filesystem.
    expect(p.basename(service.localPathFor(id)!), _key(id));
  });

  test('saveIcon skips when an icon exists unless overwrite', () async {
    final service = await makeService(_fakeDio(_pngBytes));
    const id = 'p1';
    await service.saveIcon(id: id, iconUrl: 'https://example.test/a');

    // Second save with different bytes, no overwrite → file unchanged.
    final service2 = PluginIconStorageService(
      dio: _fakeDio(const [9, 9, 9]),
      directoryProvider: () async => tempDir,
    );
    await service2.init();
    await service2.saveIcon(id: id, iconUrl: 'https://example.test/b');
    expect(File(p.join(tempDir.path, _key(id))).readAsBytesSync(), _pngBytes);

    // overwrite: true → replaced.
    await service2.saveIcon(
      id: id,
      iconUrl: 'https://example.test/b',
      overwrite: true,
    );
    expect(File(p.join(tempDir.path, _key(id))).readAsBytesSync(), const [
      9,
      9,
      9,
    ]);
  });

  test('removeIcon deletes the file and the index entry', () async {
    final service = await makeService(_fakeDio(_pngBytes));
    const id = 'p7';
    await service.saveIcon(id: id, iconUrl: 'https://example.test/c');
    expect(service.hasIcon(id), isTrue);

    await service.removeIcon(id);
    expect(service.hasIcon(id), isFalse);
    expect(service.localPathFor(id), isNull);
    expect(File(p.join(tempDir.path, _key(id))).existsSync(), isFalse);
  });

  test('SSRF-blocked URLs are refused (no file written)', () async {
    final service = await makeService(_fakeDio(_pngBytes));
    await service.saveIcon(id: 'a', iconUrl: 'http://127.0.0.1/admin');
    await service.saveIcon(id: 'b', iconUrl: 'file:///etc/passwd');
    expect(service.hasIcon('a'), isFalse);
    expect(service.hasIcon('b'), isFalse);
  });

  test('empty response body is refused', () async {
    final service = await makeService(_fakeDio(const []));
    await service.saveIcon(id: 'e', iconUrl: 'https://example.test/e');
    expect(service.hasIcon('e'), isFalse);
  });

  test('init re-indexes existing icons (survives restart)', () async {
    const id = 'persisted';
    // Simulate a previous session: a saved icon + marker + stray tmp.
    File(p.join(tempDir.path, _key(id))).writeAsBytesSync(_pngBytes);
    File(p.join(tempDir.path, '.nomedia')).writeAsBytesSync(const []);
    File(
      p.join(tempDir.path, '${_key('x')}.0.tmp'),
    ).writeAsBytesSync(const [1]);

    final service = await makeService(_fakeDio(_pngBytes));
    expect(service.hasIcon(id), isTrue);
    // `.nomedia` and the stray `.tmp` must not be indexed as icons.
    expect(service.hasIcon('x'), isFalse);
  });
}
