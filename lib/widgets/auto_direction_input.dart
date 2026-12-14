// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Auto-directional text input helper.
//
// Search fields inherit the app's ambient Directionality (LTR when the UI
// is English). Typing Arabic into an LTR field pushes the caret + text to
// the wrong side and makes editing awkward. [AutoDirectionInput] rebuilds a
// wrapped field with the base direction of its CURRENT text, so it flips to
// RTL the moment the user types Arabic (or any RTL script) and back to LTR
// for Latin — independent of the app locale.

import 'package:flutter/widgets.dart';
// Only `Bidi` — intl also exports its own `TextDirection` (LTR/RTL) which
// would shadow Flutter's `dart:ui` TextDirection used below.
import 'package:intl/intl.dart' show Bidi;

/// Base text direction inferred from [text]: RTL when it reads as
/// Arabic/Hebrew/…, LTR for Latin, and null (inherit ambient) when empty.
TextDirection? textDirectionOf(String text) {
  if (text.trim().isEmpty) return null;
  return Bidi.detectRtlDirectionality(text)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

/// Rebuilds [builder] with the live base direction of [controller]'s text.
/// Wrap a search `TextField` and pass the supplied direction to its
/// `textDirection`. Only this subtree rebuilds on each keystroke
/// (`ValueListenableBuilder` on the controller), so it's cheap even inside a
/// heavy screen.
class AutoDirectionInput extends StatelessWidget {
  const AutoDirectionInput({
    super.key,
    required this.controller,
    required this.builder,
  });

  final TextEditingController controller;
  final Widget Function(BuildContext context, TextDirection? direction) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) =>
          builder(context, textDirectionOf(value.text)),
    );
  }
}
