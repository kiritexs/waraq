// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter/widgets.dart' show LocalizationsDelegate;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import 'generated/app_localizations.dart';

/// The localizations every `MaterialApp` in the app, and in its widget
/// tests, loads.
///
/// Not the generated `AppLocalizations.localizationsDelegates`: Flutter
/// 3.50's gen-l10n still lists `flutter_localizations`' Material and
/// Cupertino delegates, whose classes the app's `material_ui` widgets no
/// longer read — they look up `material_ui`'s own `MaterialLocalizations`.
/// Without it, an English app silently falls back to the built-in English
/// strings, and an Arabic one has none at all: every `AppBar` asserts
/// "No MaterialLocalizations found". These are the `material_ui` /
/// `cupertino_ui` ones, plus the widgets layer (text direction), which
/// both share.
const List<LocalizationsDelegate<dynamic>> kAppLocalizationsDelegates = [
  AppLocalizations.delegate,
  GlobalMaterialLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
];
