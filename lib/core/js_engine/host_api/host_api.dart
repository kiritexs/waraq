// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// NOT THE PRODUCTION PATH. Read `plugin_worker.dart` instead.
//
// Plugin JS runs in a dedicated worker isolate, and the worker cannot
// import this folder (its host bridge has to live inside the isolate
// entry point), so it carries its OWN copy of the same protocol. That
// copy is the live one. Nothing outside `lib/spike/` imports anything
// here.
//
// The two have already drifted, and in the direction that matters: the
// worker's DOM handle registry is cleared at the end of every
// invocation, after a leak where each `parseHtml` / `querySelectorAll`
// retained a whole parsed document (200-500 KB) for the runtime's
// lifetime. `app_parse_html.dart` below still has the unbounded
// version, and cannot meaningfully be fixed on its own because it has
// no invocation boundary to clear on.
//
// So do not treat this as the specification — the worker's comments
// calling it "the main-isolate protocol" predate the drift. It goes
// when `lib/spike/` goes.

// Barrel for the `app.*` host API set-up helpers.
//
// Usage in the plugin invocation pipeline (Phase 2.5+):
//
//   final rt = JsRuntime();
//   await setupHostApi(rt, dio: dio, pluginId: 'arabic_novels_xyz');
//   await rt.evaluateOrThrow(pluginJs);
//   // ... call plugin methods ...
//   rt.dispose();

import 'package:dio/dio.dart';

import '../js_runtime.dart';
import 'app_parse_html.dart';
import 'app_request.dart';
import 'app_utils.dart';

export 'app_parse_html.dart';
export 'app_request.dart';
export 'app_settings.dart';
export 'app_utils.dart';

/// Installs the full `app.*` host API on [runtime]:
///
/// - `app.request(url, opts) → Promise<string>` (Phase 2.2)
/// - `app.parseHtml(html) → Promise<Node>` with DOM-like methods (Phase 2.3)
/// - `app.utils.{cleanText, absoluteUrl, parseDate}` (Phase 2.4)
///
/// Order matters slightly — `setupAppUtils` is pure JS and idempotent,
/// the others register channels. We run them sequentially to keep
/// failure modes simple.
Future<void> setupHostApi(
  JsRuntime runtime, {
  required Dio dio,
  required String pluginId,
}) async {
  await setupAppRequest(runtime, dio, pluginId: pluginId);
  await setupAppParseHtml(runtime);
  await setupAppUtils(runtime);
}
