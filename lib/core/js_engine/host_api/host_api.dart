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
