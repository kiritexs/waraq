// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// One library update at a time, across engines.
//
// The engines share nothing but the database file, so the decisive tests
// open TWO connections to one file — the same shape as the app engine and
// the WorkManager engine — and race them.

import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/updates/data/update_lease.dart';

void main() {
  late DateTime now;
  DateTime clock() => now;

  setUp(() => now = DateTime(2026, 12, 10, 12));

  group('one connection', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('the first run takes it, a second is refused', () async {
      final a = UpdateLease(db, clock: clock);
      final b = UpdateLease(db, clock: clock);
      expect(await a.acquire(), isTrue);
      expect(await b.acquire(), isFalse);
      expect(await UpdateLease.isHeld(db, clock: clock), isTrue);
    });

    test('released, it can be taken again', () async {
      final a = UpdateLease(db, clock: clock);
      expect(await a.acquire(), isTrue);
      await a.release();
      expect(await UpdateLease.isHeld(db, clock: clock), isFalse);
      expect(await UpdateLease(db, clock: clock).acquire(), isTrue);
    });

    test('a silent holder goes stale and loses it', () async {
      final a = UpdateLease(db, clock: clock);
      expect(await a.acquire(), isTrue);
      now = now.add(kUpdateLeaseStaleAfter + const Duration(seconds: 1));
      final b = UpdateLease(db, clock: clock);
      expect(await b.acquire(), isTrue);
      // The old holder must notice and stop, and must not free b's lease.
      expect(await a.heartbeat(), LeaseStatus.lost);
      await a.release();
      expect(await b.heartbeat(), LeaseStatus.held);
    });

    test('a heartbeat keeps it from going stale', () async {
      final a = UpdateLease(db, clock: clock);
      expect(await a.acquire(), isTrue);
      now = now.add(const Duration(minutes: 2));
      expect(await a.heartbeat(), LeaseStatus.held);
      now = now.add(const Duration(minutes: 2));
      expect(await UpdateLease(db, clock: clock).acquire(), isFalse);
    });

    test('cancel reaches the runner at its next heartbeat', () async {
      final a = UpdateLease(db, clock: clock);
      expect(await UpdateLease.requestCancel(db, clock: clock), isFalse);
      expect(await a.acquire(), isTrue);
      expect(await UpdateLease.requestCancel(db, clock: clock), isTrue);
      expect(await a.heartbeat(), LeaseStatus.cancelRequested);
    });

    test('a new run does not inherit an old cancel request', () async {
      final a = UpdateLease(db, clock: clock);
      expect(await a.acquire(), isTrue);
      await UpdateLease.requestCancel(db, clock: clock);
      await a.release();
      final b = UpdateLease(db, clock: clock);
      expect(await b.acquire(), isTrue);
      expect(await b.heartbeat(), LeaseStatus.held);
    });

    test('a heartbeat from the future (clock went back) is stale', () async {
      final a = UpdateLease(db, clock: clock);
      expect(await a.acquire(), isTrue);
      // The clock jumps back a day: a's heartbeat now lies in the future.
      now = now.subtract(const Duration(days: 1));
      expect(await UpdateLease.isHeld(db, clock: clock), isFalse);
      expect(await UpdateLease(db, clock: clock).acquire(), isTrue);
    });

    test('a corrupt row is treated as free, not as an error', () async {
      await db.customStatement(
        "INSERT INTO app_settings (key, value) VALUES "
        "('library_update_lease', 'not json')",
      );
      expect(await UpdateLease(db, clock: clock).acquire(), isTrue);
    });
  });

  group('two connections to one file', () {
    late Directory dir;
    late AppDatabase app;
    late AppDatabase background;

    setUp(() async {
      // Two AppDatabase instances on one file IS the situation under test
      // (the app engine and the WorkManager engine), not a mistake.
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = false,
      );
      dir = await Directory.systemTemp.createTemp('lease_test');
      final file = File('${dir.path}/db.sqlite');
      app = AppDatabase.forTesting(NativeDatabase(file));
      // Open the first so the schema exists before the second connects.
      await app.customSelect('SELECT 1').get();
      background = AppDatabase.forTesting(NativeDatabase(file));
    });

    tearDown(() async {
      await app.close();
      await background.close();
      await dir.delete(recursive: true);
    });

    test('exactly one of two racing engines wins', () async {
      final results = await Future.wait([
        UpdateLease(app, clock: clock).acquire(),
        UpdateLease(background, clock: clock).acquire(),
      ]);
      expect(results.where((r) => r), hasLength(1));
    });

    test('cancel from one engine stops the run in the other', () async {
      final runner = UpdateLease(background, clock: clock);
      expect(await runner.acquire(), isTrue);
      expect(await UpdateLease.isHeld(app, clock: clock), isTrue);
      expect(await UpdateLease.requestCancel(app, clock: clock), isTrue);
      expect(await runner.heartbeat(), LeaseStatus.cancelRequested);
    });
  });
}
