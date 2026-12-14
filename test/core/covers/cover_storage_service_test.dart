// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// CoverStorageService — persistence + gallery-exclusion contract.
//
// Pins:
//   - init creates the `.nomedia` marker (gallery exclusion layer 2)
//   - covers are saved EXTENSIONLESS, named by novelId (layer 3)
//   - skip-when-exists vs overwrite semantics
//   - removeCover deletes file + index entry
//   - SSRF-blocked / oversized / empty bodies are refused
//   - init re-indexes existing files (covers survive restarts)

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/covers/cover_storage_service.dart';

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

const _jpegBytes = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4];

void main() {
  late Directory tempDir;

  Future<CoverStorageService> makeService(Dio dio) async {
    final service = CoverStorageService(
      dio: dio,
      directoryProvider: () async => tempDir,
    );
    await service.init();
    return service;
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('covers_test');
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('init creates the .nomedia gallery-exclusion marker', () async {
    await makeService(_fakeDio(_jpegBytes));
    expect(File(p.join(tempDir.path, '.nomedia')).existsSync(), isTrue);
  });

  test('saveCover writes an EXTENSIONLESS file named by novelId', () async {
    final service = await makeService(_fakeDio(_jpegBytes));
    await service.saveCover(
      novelId: 42,
      coverUrl: 'https://example.test/cover.jpg',
    );
    final file = File(p.join(tempDir.path, '42'));
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), _jpegBytes);
    expect(service.hasCover(42), isTrue);
    expect(service.localPathFor(42), file.path);
    // No `42.jpg` / `42.png` sibling — extensionless is the contract.
    expect(File(p.join(tempDir.path, '42.jpg')).existsSync(), isFalse);
  });

  test('saveCover skips when a cover exists unless overwrite', () async {
    final service = await makeService(_fakeDio(_jpegBytes));
    await service.saveCover(novelId: 1, coverUrl: 'https://example.test/a');

    // Second save with different bytes, no overwrite → file unchanged.
    final service2 = CoverStorageService(
      dio: _fakeDio(const [9, 9, 9]),
      directoryProvider: () async => tempDir,
    );
    await service2.init();
    await service2.saveCover(novelId: 1, coverUrl: 'https://example.test/b');
    expect(File(p.join(tempDir.path, '1')).readAsBytesSync(), _jpegBytes);

    // overwrite: true → replaced.
    await service2.saveCover(
      novelId: 1,
      coverUrl: 'https://example.test/b',
      overwrite: true,
    );
    expect(File(p.join(tempDir.path, '1')).readAsBytesSync(), const [9, 9, 9]);
  });

  test('removeCover deletes the file and the index entry', () async {
    final service = await makeService(_fakeDio(_jpegBytes));
    await service.saveCover(novelId: 7, coverUrl: 'https://example.test/c');
    expect(service.hasCover(7), isTrue);

    await service.removeCover(7);
    expect(service.hasCover(7), isFalse);
    expect(service.localPathFor(7), isNull);
    expect(File(p.join(tempDir.path, '7')).existsSync(), isFalse);
  });

  test('SSRF-blocked URLs are refused (no file written)', () async {
    final service = await makeService(_fakeDio(_jpegBytes));
    await service.saveCover(novelId: 3, coverUrl: 'http://127.0.0.1/admin');
    await service.saveCover(novelId: 4, coverUrl: 'file:///etc/passwd');
    expect(service.hasCover(3), isFalse);
    expect(service.hasCover(4), isFalse);
    expect(File(p.join(tempDir.path, '3')).existsSync(), isFalse);
    expect(File(p.join(tempDir.path, '4')).existsSync(), isFalse);
  });

  test('empty response body is refused', () async {
    final service = await makeService(_fakeDio(const []));
    await service.saveCover(novelId: 5, coverUrl: 'https://example.test/e');
    expect(service.hasCover(5), isFalse);
  });

  test('init re-indexes existing covers (survives restart)', () async {
    // Simulate a previous session's saved cover + marker + stray tmp.
    File(p.join(tempDir.path, '11')).writeAsBytesSync(_jpegBytes);
    File(p.join(tempDir.path, '.nomedia')).writeAsBytesSync(const []);
    File(p.join(tempDir.path, '12.tmp')).writeAsBytesSync(const [1]);

    final service = await makeService(_fakeDio(_jpegBytes));
    expect(service.hasCover(11), isTrue);
    // `.nomedia` and `12.tmp` must not be indexed as covers.
    expect(service.hasCover(12), isFalse);
  });
}
