// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Background-check scheduling.
//
// The constraint mapping is the part worth pinning: it is handed
// straight to the OS, it is invisible from inside the app, and getting
// it wrong costs the user real money or real battery — a "wifi only"
// setting that maps to `connected` checks a whole library over mobile
// data, and nothing in the app would ever show that it happened.

import 'package:flutter_test/flutter_test.dart';
import 'package:workmanager/workmanager.dart';

import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/updates/data/update_scheduler.dart';

void main() {
  group('intervals', () {
    test('never carries no period, so nothing is scheduled', () {
      expect(AutoUpdateInterval.never.period, isNull);
      expect(AutoUpdateInterval.never.isEnabled, isFalse);
    });

    test('the default is off', () {
      // Background work costs battery and data on a device the user has
      // not yet decided to trust us with. It should be a choice, not
      // something discovered in a battery report.
      expect(AutoUpdateInterval.fromKey(null), AutoUpdateInterval.never);
      expect(AutoUpdateInterval.fromKey('nonsense'), AutoUpdateInterval.never);
    });

    test('every offered period clears the OS minimum', () {
      // WorkManager refuses anything under 15 minutes and batches
      // aggressively above it. An option the platform cannot honour is
      // a promise the app cannot keep.
      for (final i in AutoUpdateInterval.values) {
        final period = i.period;
        if (period == null) continue;
        expect(
          period,
          greaterThanOrEqualTo(const Duration(minutes: 15)),
          reason: '${i.key} is below the WorkManager minimum',
        );
      }
    });

    test('keys round-trip, so a stored setting survives an upgrade', () {
      for (final i in AutoUpdateInterval.values) {
        expect(AutoUpdateInterval.fromKey(i.key), i);
      }
    });
  });

  group('constraints', () {
    test('wifi-only maps to UNMETERED, not merely connected', () {
      final c = buildUpdateConstraints(
        const UpdateRestrictions(wifiOnly: true),
      );
      expect(c.networkType, NetworkType.unmetered);
    });

    test('wifi-only off still requires a connection', () {
      // `connected` rather than `notRequired`: a sweep with no network
      // fails every novel, records every source as unhealthy, and burns
      // a wakeup to do it.
      final c = buildUpdateConstraints(
        const UpdateRestrictions(wifiOnly: false),
      );
      expect(c.networkType, NetworkType.connected);
    });

    test('charging is off by default and passes through when set', () {
      expect(
        buildUpdateConstraints(const UpdateRestrictions()).requiresCharging,
        isFalse,
      );
      expect(
        buildUpdateConstraints(
          const UpdateRestrictions(chargingOnly: true),
        ).requiresCharging,
        isTrue,
      );
    });

    test('a low battery always blocks the check', () {
      // Unconditional: a library check is never urgent enough to finish
      // off a nearly-flat battery, and a user whose phone died overnight
      // because of one turns the feature off forever.
      for (final r in [
        const UpdateRestrictions(),
        const UpdateRestrictions(wifiOnly: false, chargingOnly: true),
      ]) {
        expect(buildUpdateConstraints(r).requiresBatteryNotLow, isTrue);
      }
    });

    test('wifi-only defaults ON', () {
      // Checking a large library issues a request per novel. Doing that
      // on someone's metered connection without asking is the kind of
      // default that shows up on a bill.
      expect(const UpdateRestrictions().wifiOnly, isTrue);
    });
  });

  group('notification preferences', () {
    test('both categories default on', () {
      // The permission is the gate. Someone who granted it wants what
      // they granted it for; an extra off-by-default switch just makes
      // the feature look broken.
      const p = NotificationPrefs();
      expect(p.newChapters, isTrue);
      expect(p.downloads, isTrue);
    });

    test('copyWith changes one field and leaves the other', () {
      const p = NotificationPrefs();
      expect(p.copyWith(downloads: false).newChapters, isTrue);
      expect(p.copyWith(downloads: false).downloads, isFalse);
    });
  });
}
