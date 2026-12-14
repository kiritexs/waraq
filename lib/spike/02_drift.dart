// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 0.2 spike — verify Drift + sqlite3_flutter_libs works on Windows.
//
// Run:
//   dart run build_runner build --delete-conflicting-outputs
//   flutter run -d windows -t lib/spike/02_drift.dart
//
// What we're proving: the Drift code-gen pipeline runs, the SQLite native
// library loads via FFI, and full CRUD round-trips through an in-memory
// Drift database.
//
// This file lives under lib/spike/ and will be deleted before v1 ships.

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
// Hide Material's Table widget — it collides with Drift's Table base class.
import 'package:material_ui/material_ui.dart' hide Table;

part '02_drift.g.dart';

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get body => text()();
}

@DriftDatabase(tables: [Notes])
class SpikeDatabase extends _$SpikeDatabase {
  SpikeDatabase() : super(NativeDatabase.memory());

  @override
  int get schemaVersion => 1;
}

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Phase 0.2 — Drift Smoke Test',
      home: SpikeHome(),
    );
  }
}

class SpikeHome extends StatefulWidget {
  const SpikeHome({super.key});

  @override
  State<SpikeHome> createState() => _SpikeHomeState();
}

class _SpikeHomeState extends State<SpikeHome> {
  final List<String> _log = [];
  bool _running = false;

  void _print(String line) {
    // ignore: avoid_print
    print('[spike] $line');
    if (mounted) setState(() => _log.add(line));
  }

  Future<void> _runTests() async {
    if (_running) return;
    setState(() {
      _running = true;
      _log.clear();
    });
    _print('--- Phase 0.2 starting ---');

    SpikeDatabase? dbToClose;
    var passed = 0;
    var failed = 0;

    try {
      final db = SpikeDatabase();
      dbToClose = db;
      _print('OK Drift in-memory DB created');
      passed++;

      // Insert 3 notes
      final id1 = await db
          .into(db.notes)
          .insert(NotesCompanion.insert(body: 'first note'));
      final id2 = await db
          .into(db.notes)
          .insert(NotesCompanion.insert(body: 'second note'));
      final id3 = await db
          .into(db.notes)
          .insert(NotesCompanion.insert(body: 'third note'));
      _print('OK inserted 3 notes (ids: $id1, $id2, $id3)');
      passed++;

      // Query all
      final all = await db.select(db.notes).get();
      if (all.length == 3) {
        _print('OK select all returned 3 rows');
        passed++;
      } else {
        _print('FAIL select all: expected 3, got ${all.length}');
        failed++;
      }

      // Query by ID
      final note2 = await (db.select(
        db.notes,
      )..where((t) => t.id.equals(id2))).getSingle();
      if (note2.body == 'second note') {
        _print('OK select by id: "${note2.body}"');
        passed++;
      } else {
        _print(
          'FAIL select by id: expected "second note", got "${note2.body}"',
        );
        failed++;
      }

      // Update
      await (db.update(db.notes)..where((t) => t.id.equals(id1))).write(
        const NotesCompanion(body: Value('updated first')),
      );
      final updated = await (db.select(
        db.notes,
      )..where((t) => t.id.equals(id1))).getSingle();
      if (updated.body == 'updated first') {
        _print('OK update: "${updated.body}"');
        passed++;
      } else {
        _print('FAIL update: got "${updated.body}"');
        failed++;
      }

      // Delete
      await (db.delete(db.notes)..where((t) => t.id.equals(id3))).go();
      final remaining = await db.select(db.notes).get();
      if (remaining.length == 2) {
        _print('OK delete: 2 rows remaining');
        passed++;
      } else {
        _print('FAIL delete: ${remaining.length} rows remaining');
        failed++;
      }

      // Where clause + count
      final firstCount =
          await (db.selectOnly(db.notes)
                ..addColumns([db.notes.id.count()])
                ..where(db.notes.body.like('%first%')))
              .map((row) => row.read(db.notes.id.count()))
              .getSingle();
      if (firstCount == 1) {
        _print('OK count where body LIKE "%first%": $firstCount');
        passed++;
      } else {
        _print('FAIL count: expected 1, got $firstCount');
        failed++;
      }
    } catch (e, st) {
      _print('FATAL $e');
      _print(st.toString().split('\n').take(5).join('\n'));
      failed++;
    } finally {
      try {
        await dbToClose?.close();
        _print('OK DB closed cleanly');
        passed++;
      } catch (e) {
        _print('FAIL close: $e');
        failed++;
      }

      _print('');
      _print('=== Phase 0.2 RESULT: $passed passed, $failed failed ===');

      if (mounted) setState(() => _running = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runTests());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phase 0.2 — Drift Smoke'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Re-run',
            onPressed: _running ? null : _runTests,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: SelectableText(
            _log.join('\n'),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}
