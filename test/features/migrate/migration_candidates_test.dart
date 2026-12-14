// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/features/migrate/data/migrate_providers.dart';

typedef _Result = ({String url, String title, String? coverUrl});

_Result _r(String url) => (url: url, title: 't', coverUrl: null);

void main() {
  test('same source: the novel itself is never its own target', () {
    // On a same-source migration a title search usually finds the novel
    // first; picking it would "migrate" a novel onto itself (Mihon:
    // MigrationListViewModel refuses the same url on the same source).
    const req = MigrateRequest(
      sourcePluginId: 'np',
      targetPluginId: 'np',
      novelIds: [1],
    );
    expect(
      migrationCandidates(
        [_r('/old'), _r('/np-light/new'), _r('')],
        request: req,
        novelUrl: '/old',
      ).map((r) => r.url),
      ['/np-light/new'],
    );
  });

  test('another source: an equal URL string is a different novel', () {
    const req = MigrateRequest(
      sourcePluginId: 'a',
      targetPluginId: 'b',
      novelIds: [1],
    );
    expect(req.isSameSource, isFalse);
    expect(
      migrationCandidates(
        [_r('/novel'), _r('')],
        request: req,
        novelUrl: '/novel',
      ).map((r) => r.url),
      ['/novel'],
    );
  });
}
