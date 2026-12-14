// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-language repository names: the rules.
//
// A repository can name itself per app language (`repo.names`), falling
// back to its plain `repo.name`. The map travels through the manifest, the
// database and backups, so a malformed field must degrade to "no
// translations" rather than break a repository load.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_service.dart';
import 'package:novel/features/plugin_repos/data/repo_names.dart';

const _hibrAr = 'حبر'; // حبر

void main() {
  group('parseRepoNames', () {
    test('reads language code → name', () {
      expect(parseRepoNames({'ar': _hibrAr, 'en': 'Hibr'}), {
        'ar': _hibrAr,
        'en': 'Hibr',
      });
    });

    test('normalises codes and trims names', () {
      expect(parseRepoNames({' AR ': '  $_hibrAr  '}), {'ar': _hibrAr});
    });

    test('ignores what is not a name, keeps the rest', () {
      expect(
        parseRepoNames({'ar': _hibrAr, 'en': 42, '': 'x', 'fr': '  ', 7: 'y'}),
        {'ar': _hibrAr},
      );
    });

    test('anything but a map is no names', () {
      for (final raw in [
        null,
        'Hibr',
        3,
        ['ar'],
      ]) {
        expect(parseRepoNames(raw), isEmpty, reason: '$raw');
      }
    });
  });

  group('stored form', () {
    test('round-trips, and stores nothing when there are none', () {
      final stored = encodeRepoNames({'ar': _hibrAr});
      expect(decodeRepoNames(stored), {'ar': _hibrAr});
      expect(encodeRepoNames(const {}), isNull);
      expect(decodeRepoNames(null), isEmpty);
    });

    test('a value that does not decode reads as no names', () {
      expect(decodeRepoNames('{not json'), isEmpty);
      expect(decodeRepoNames('["ar"]'), isEmpty);
    });
  });

  group('which name is shown', () {
    test('the app language when the repository has it, else the default', () {
      final names = {'ar': _hibrAr};
      expect(
        repoDisplayName(name: 'Hibr', names: names, languageCode: 'ar'),
        _hibrAr,
      );
      expect(
        repoDisplayName(name: 'Hibr', names: names, languageCode: 'en'),
        'Hibr',
      );
      expect(
        repoDisplayName(name: 'Hibr', names: names, languageCode: 'AR'),
        _hibrAr,
      );
    });

    test('a stored repository falls back to its name, then to nothing', () {
      PluginRepoEntity repo({String? name, String? names}) => PluginRepoEntity(
        id: 1,
        url: 'https://example.test/index.min.json',
        enabled: true,
        name: name,
        localizedNames: names,
      );
      final withNames = repo(
        name: 'Hibr',
        names: encodeRepoNames({'ar': _hibrAr}),
      );
      expect(withNames.displayNameIn('ar'), _hibrAr);
      expect(withNames.displayNameIn('en'), 'Hibr');
      expect(repo(name: 'Hibr').displayNameIn('ar'), 'Hibr');
      expect(
        repo().displayNameIn('ar'),
        isNull,
        reason: 'callers show the URL',
      );
      expect(
        repo(name: '').displayNameIn('ar'),
        isNull,
        reason: 'an empty name showed as a blank line instead of the URL',
      );
    });
  });

  group('the manifest', () {
    test('reads repo.names next to repo.name', () {
      final manifest = RepoManifest.fromJson({
        'repo': {
          'name': 'Hibr',
          'names': {'ar': _hibrAr},
        },
        'plugins': const <Map<String, dynamic>>[],
      }, fallbackName: 'fallback');
      expect(manifest.name, 'Hibr');
      expect(manifest.localizedNames, {'ar': _hibrAr});
    });

    test('a repository with only a name still loads, with no translations', () {
      final manifest = RepoManifest.fromJson({
        'repo': {'name': 'Plain'},
        'plugins': const <Map<String, dynamic>>[],
      }, fallbackName: 'fallback');
      expect(manifest.name, 'Plain');
      expect(manifest.localizedNames, isEmpty);
    });

    test('a malformed names field does not break the manifest', () {
      final manifest = RepoManifest.fromJson({
        'repo': {'name': 'Odd', 'names': 'not a map'},
        'plugins': const <Map<String, dynamic>>[],
      }, fallbackName: 'fallback');
      expect(manifest.name, 'Odd');
      expect(manifest.localizedNames, isEmpty);
    });
  });
}
