// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Platform-style branch point.
//
// The app keeps ONE hand-crafted design system, but a few surfaces adopt
// native iOS conventions (system font + type scale, Cupertino controls,
// tab bar) so the app reads as an iOS app on iPhone/iPad while staying a
// Material app on Android and a desktop app on Windows/Linux/macOS.
//
// Everything routes through here rather than testing the platform inline,
// so the rule is stated once and a widget test can flip it by overriding
// `ThemeData.platform`.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// True when the running platform should get iOS-native styling.
///
/// Deliberately iOS-only, NOT "Apple": macOS runs the desktop shell with a
/// custom title bar and reads as a desktop app, so it keeps the Material
/// type scale and controls.
bool isIOSStyle(BuildContext context) {
  return Theme.of(context).platform == TargetPlatform.iOS;
}

/// Platform used to build the top-level themes, before any `BuildContext`
/// with a `Theme` exists. Tests override via
/// `debugDefaultTargetPlatformOverride`.
TargetPlatform get stylePlatform => defaultTargetPlatform;

/// True when [platform] should get iOS-native styling. Theme-builder side
/// of [isIOSStyle], for code that only has a [TargetPlatform].
bool isIOSPlatform(TargetPlatform platform) => platform == TargetPlatform.iOS;
