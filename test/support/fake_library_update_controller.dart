// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A library update controller that runs nothing: it holds the state it is
// given and records what screens ask of it.

import 'package:novel/features/updates/data/library_update_controller.dart';
import 'package:novel/features/updates/data/library_update_rules.dart';

class FakeLibraryUpdateController extends LibraryUpdateController {
  FakeLibraryUpdateController([this.initial = const LibraryUpdateState.idle()]);

  final LibraryUpdateState initial;
  final List<LibraryUpdateRequest> started = [];
  int cancels = 0;

  @override
  LibraryUpdateState build() => initial;

  @override
  Future<LibraryUpdateStart> start(LibraryUpdateRequest request) async {
    started.add(request);
    return LibraryUpdateStart.started;
  }

  @override
  Future<void> cancel() async => cancels++;
}
