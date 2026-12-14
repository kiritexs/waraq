// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// One library update at a time — across engines.
//
// WHY A DATABASE ROW
// ------------------
// A manual update runs in the app's engine; a scheduled one runs in the
// engine WorkManager starts for it. They share the process but not one
// byte of Dart memory, so a `bool _running` (or a Riverpod provider) in
// either is invisible to the other — which is how a background sweep and
// a pull-to-refresh used to hammer the same sources side by side. What
// they DO share is the database file, so the lock lives there.
//
// Every operation is ONE `UPDATE … WHERE` statement. SQLite runs each
// statement atomically, so two engines racing for the lease cannot both
// win: the second one's WHERE no longer matches and it updates 0 rows.
// No read-then-write, no transaction to upgrade.
//
// A lease is not a lock: it carries a heartbeat, and one that has not
// beaten for [kUpdateLeaseStaleAfter] is free to take. A run killed by the
// OS mid-sweep therefore blocks the next one for minutes, not forever.
//
// The same row carries a cancel request, so "Cancel" works no matter which
// engine is running the update: the runner sees it at its next heartbeat.

import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';

/// How often a running update proves it is alive.
const Duration kUpdateLeaseHeartbeat = Duration(seconds: 20);

/// A lease this old is abandoned. Well above the heartbeat and above the
/// longest single plugin call (90 s), so a slow source never loses its
/// lease mid-request.
const Duration kUpdateLeaseStaleAfter = Duration(minutes: 3);

/// What a heartbeat found.
enum LeaseStatus {
  /// Still ours, carry on.
  held,

  /// Someone asked this update to stop.
  cancelRequested,

  /// No longer ours — it went stale and another run took it. Stop without
  /// touching the row.
  lost,
}

class UpdateLease {
  UpdateLease(
    this._db, {
    DateTime Function() clock = DateTime.now,
    Duration staleAfter = kUpdateLeaseStaleAfter,
    String? owner,
  }) : _clock = clock,
       _staleAfter = staleAfter,
       owner = owner ?? _newOwnerId();

  final AppDatabase _db;
  final DateTime Function() _clock;
  final Duration _staleAfter;

  /// Identifies this run in the row, so only it can beat or release.
  final String owner;

  static const String _key = AppSettingKeys.libraryUpdateLease;

  // `CASE` rather than `json_valid(value) AND json_extract(…)`: SQLite
  // does not promise to short-circuit AND, and json_extract on a value
  // that is not JSON raises an error instead of returning NULL.
  static const String _heartbeatExpr =
      "CASE WHEN json_valid(value) THEN json_extract(value, '\$.hb') END";
  static const String _ownerExpr =
      "CASE WHEN json_valid(value) THEN json_extract(value, '\$.owner') END";

  /// Takes the lease when nobody holds it or the holder went silent.
  /// True when this run now holds it.
  Future<bool> acquire() async {
    final now = _clock().millisecondsSinceEpoch;
    // The row has to exist for the UPDATE to claim it.
    await _db.customInsert(
      "INSERT OR IGNORE INTO app_settings (key, value) VALUES (?, '')",
      variables: [Variable<String>(_key)],
      updates: const {},
    );
    final claimed = await _db.customUpdate(
      'UPDATE app_settings SET value = ? '
      'WHERE key = ? AND (value = \'\' '
      'OR COALESCE($_heartbeatExpr, 0) < ? '
      // A heartbeat from the FUTURE means the clock went back; trusting it
      // would block every update for as long as the jump.
      'OR COALESCE($_heartbeatExpr, 0) > ?)',
      variables: [
        Variable<String>(
          jsonEncode({'owner': owner, 'hb': now, 'cancel': false}),
        ),
        Variable<String>(_key),
        Variable<int>(now - _staleAfter.inMilliseconds),
        Variable<int>(now + _staleAfter.inMilliseconds),
      ],
      // Nothing watches the lease; telling every settings stream that
      // app_settings changed would re-run them all every heartbeat.
      updates: const {},
    );
    return claimed == 1;
  }

  /// Proves this run is alive, and reports whether it should carry on.
  Future<LeaseStatus> heartbeat() async {
    final beat = await _db.customUpdate(
      "UPDATE app_settings SET value = json_set(value, '\$.hb', ?) "
      'WHERE key = ? AND $_ownerExpr = ?',
      variables: [
        Variable<int>(_clock().millisecondsSinceEpoch),
        Variable<String>(_key),
        Variable<String>(owner),
      ],
      updates: const {},
    );
    if (beat != 1) return LeaseStatus.lost;
    final row = await _db
        .customSelect(
          // Guarded like the rest: a release can land between the beat
          // and this read and leave the value ''.
          "SELECT CASE WHEN json_valid(value) "
          "THEN json_extract(value, '\$.cancel') END AS cancel "
          'FROM app_settings WHERE key = ?',
          variables: [Variable<String>(_key)],
        )
        .getSingleOrNull();
    final cancel = row?.data['cancel'];
    return cancel == 1 || cancel == true
        ? LeaseStatus.cancelRequested
        : LeaseStatus.held;
  }

  /// Frees the lease — only if this run still holds it.
  Future<void> release() async {
    await _db.customUpdate(
      "UPDATE app_settings SET value = '' WHERE key = ? AND $_ownerExpr = ?",
      variables: [Variable<String>(_key), Variable<String>(owner)],
      updates: const {},
    );
  }

  /// Asks whichever update is running — in this engine or another — to
  /// stop at its next heartbeat. False when none is running.
  static Future<bool> requestCancel(
    AppDatabase db, {
    DateTime Function() clock = DateTime.now,
    Duration staleAfter = kUpdateLeaseStaleAfter,
  }) async {
    final now = clock().millisecondsSinceEpoch;
    final cutoff = now - staleAfter.inMilliseconds;
    final ceiling = now + staleAfter.inMilliseconds;
    final n = await db.customUpdate(
      "UPDATE app_settings SET value = json_set(value, '\$.cancel', json('true')) "
      'WHERE key = ? AND COALESCE($_heartbeatExpr, 0) BETWEEN ? AND ?',
      variables: [
        Variable<String>(_key),
        Variable<int>(cutoff),
        Variable<int>(ceiling),
      ],
      updates: const {},
    );
    return n == 1;
  }

  /// Whether an update is running anywhere right now.
  static Future<bool> isHeld(
    AppDatabase db, {
    DateTime Function() clock = DateTime.now,
    Duration staleAfter = kUpdateLeaseStaleAfter,
  }) async {
    final now = clock().millisecondsSinceEpoch;
    final cutoff = now - staleAfter.inMilliseconds;
    final ceiling = now + staleAfter.inMilliseconds;
    final row = await db
        .customSelect(
          'SELECT 1 FROM app_settings '
          'WHERE key = ? AND COALESCE($_heartbeatExpr, 0) BETWEEN ? AND ?',
          variables: [
        Variable<String>(_key),
        Variable<int>(cutoff),
        Variable<int>(ceiling),
      ],
        )
        .getSingleOrNull();
    return row != null;
  }

  static String _newOwnerId() {
    final r = Random.secure();
    return List.generate(4, (_) => r.nextInt(1 << 32).toRadixString(16)).join();
  }
}
