// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod provider exposing the singleton `AppDatabase`.
//
// Override in tests with:
//   ProviderScope(
//     overrides: [
//       databaseProvider.overrideWithValue(
//         AppDatabase.forTesting(NativeDatabase.memory()),
//       ),
//     ],
//   )

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
