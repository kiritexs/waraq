// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Licences that Flutter's licence page can't find by itself.
//
// `showLicensePage` lists every package's LICENSE file on its own. These
// ship inside Waraq without one, and their licences ask that the notice
// travels with every copy, builds included:
//   * code ported from Mihon (Apache-2.0, section 4: a copy of the licence
//     and Mihon's copyright notice);
//   * QuickJS, compiled into the app by flutter_qjs (MIT);
//   * Microsoft's WebView2 loader, bundled on Windows (BSD-style);
//   * the Public Suffix List (MPL-2.0: tell people where its source is).
// The texts are bundled from `LICENSES/`; docs/THIRD_PARTY_NOTICES.md lists the
// same things for people reading the repository.

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const String _mihonNotice =
    'Waraq ports two files from Mihon (https://github.com/mihonapp/mihon): '
    'chapter_number.dart (from ChapterRecognition.kt) and fetch_interval.dart '
    '(from FetchInterval.kt), translated from Kotlin to Dart and changed for '
    'Waraq.\n\n'
    'Copyright \u00a9 2015 Javier Tom\u00e1s\n'
    'Copyright \u00a9 2024 Mihon Open Source Project\n\n'
    'Licensed under the Apache License, Version 2.0:\n\n';

const String _publicSuffixNotice =
    'Waraq includes the Public Suffix List (https://publicsuffix.org), used to '
    'keep a site from setting cookies for a whole domain.\n\n'
    'This Source Code Form is subject to the terms of the Mozilla Public '
    'License, v. 2.0. If a copy of the MPL was not distributed with this '
    'file, You can obtain one at https://mozilla.org/MPL/2.0/.\n\n'
    'The list\'s source: https://github.com/publicsuffix/list';

/// Adds the licences above to Flutter's licence registry. Call once at
/// start, after the binding is initialised.
void registerAppLicenses() {
  LicenseRegistry.addLicense(() async* {
    final apache = await rootBundle.loadString('LICENSES/Apache-2.0.txt');
    yield LicenseEntryWithLineBreaks(const ['Mihon'], _mihonNotice + apache);
    yield LicenseEntryWithLineBreaks(const [
      'QuickJS',
    ], await rootBundle.loadString('LICENSES/QuickJS-MIT.txt'));
    yield const LicenseEntryWithLineBreaks([
      'Public Suffix List',
    ], _publicSuffixNotice);
    if (!kIsWeb && Platform.isWindows) {
      yield LicenseEntryWithLineBreaks(const [
        'Microsoft Edge WebView2',
      ], await rootBundle.loadString('LICENSES/WebView2-SDK.txt'));
    }
  });
}
