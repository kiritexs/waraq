// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 5c tests — semver-ish version comparator + Available-row state
// resolver. Both are pure Dart so we keep them in a single fast file.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/utils/version_compare.dart';
import 'package:novel/features/plugin_repos/ui/available_plugins_section.dart';

void main() {
  group('compareVersions', () {
    test('equal versions return 0', () {
      expect(compareVersions('1.0.0', '1.0.0'), 0);
    });

    test('patch / minor / major bumps return positive', () {
      expect(compareVersions('1.0.1', '1.0.0'), greaterThan(0));
      expect(compareVersions('1.1.0', '1.0.9'), greaterThan(0));
      expect(compareVersions('2.0.0', '1.99.99'), greaterThan(0));
    });

    test('older versions return negative', () {
      expect(compareVersions('1.0.0', '1.0.1'), lessThan(0));
      expect(compareVersions('1.0.0', '2.0.0'), lessThan(0));
    });

    test('missing trailing components are treated as zero', () {
      expect(compareVersions('1.0', '1.0.0'), 0);
      expect(compareVersions('1', '1.0.0'), 0);
      expect(compareVersions('1.0.1', '1.0'), greaterThan(0));
    });

    test('pre-release and build metadata are stripped before compare', () {
      // We do NOT spec pre-release ordering — both versions are
      // treated as their core `MAJOR.MINOR.PATCH` for comparison.
      expect(compareVersions('1.0.0-beta', '1.0.0'), 0);
      expect(compareVersions('1.0.0+build', '1.0.0'), 0);
      expect(
        compareVersions('1.0.1-rc1', '1.0.0+exp.sha.5114f85'),
        greaterThan(0),
      );
    });

    test('garbage components are treated as zero, not thrown', () {
      expect(compareVersions('abc', 'def'), 0);
      expect(compareVersions('1.x.0', '1.0.0'), 0);
      expect(compareVersions('', ''), 0);
    });
  });

  group('isNewerVersion', () {
    test('returns true when candidate is strictly newer', () {
      expect(isNewerVersion('1.1.0', '1.0.0'), isTrue);
      expect(isNewerVersion('2.0.0', '1.99.0'), isTrue);
    });

    test('returns false when candidate is equal or older', () {
      expect(isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(isNewerVersion('1.0.0', '1.0.1'), isFalse);
    });
  });

  group('resolveAvailableRowState', () {
    test('null installed → notInstalled', () {
      expect(
        resolveAvailableRowState(
          installedVersion: null,
          manifestVersion: '1.0.0',
        ),
        AvailableRowState.notInstalled,
      );
    });

    test('manifest newer than installed → updateAvailable', () {
      expect(
        resolveAvailableRowState(
          installedVersion: '1.0.0',
          manifestVersion: '1.1.0',
        ),
        AvailableRowState.updateAvailable,
      );
    });

    test('manifest equal to installed → upToDate', () {
      expect(
        resolveAvailableRowState(
          installedVersion: '1.0.0',
          manifestVersion: '1.0.0',
        ),
        AvailableRowState.upToDate,
      );
    });

    test(
      'installed is newer than manifest (rare — user side-loaded) → upToDate, no downgrade prompt',
      () {
        expect(
          resolveAvailableRowState(
            installedVersion: '2.0.0',
            manifestVersion: '1.0.0',
          ),
          AvailableRowState.upToDate,
        );
      },
    );
  });
}
