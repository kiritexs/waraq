// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Maps low-level errors to user-facing messages.
//
// Plugin failures bubble up to the UI as a `PluginException` whose
// message is whatever the host call threw — for network problems
// that's a `DioException` / `SocketException` string (e.g.
// "connectionError", "Failed host lookup", "socket is not connected").
// Those strings are useless to a user, so the screens swap in a clear,
// localized "no connection" message when the error looks
// network-related.
//
// Both [isConnectionError] and [connectionErrorMessage] read from a
// single shared needle list — previously they had diverging lists
// (e.g. 'connection closed' / 'connection reset' / 'xmlhttprequest'
// appeared in the message helper but not the bool), so Updates'
// `result.errors.values.every(isConnectionError)` could disagree with
// each per-screen toast over the same error.

import 'package:flutter/widgets.dart';

import '../../l10n/generated/app_localizations.dart';
import '../network/cloudflare/cloudflare_exception.dart';
import '../plugins/plugin_service.dart';
import '../plugins/plugin_trust_service.dart';

/// Substrings (lowercased) that mark an error string as
/// network/connection-related. Ordered by approximate hit-rate to make
/// `Iterable.any(contains)` short-circuit on the common cases first.
///
/// Note: `'timeoutexception'` will also match a `TimeoutException`
/// thrown from non-network code (e.g. a plugin wrapping
/// `Future.timeout` on a parse step) — accepted trade-off, the
/// false-positive rate is far lower than the false-negative cost of
/// dropping it. `'no address associated with'` is intentionally
/// narrower than the previous `'no address'`, which collided with
/// plugin error messages like 'no address element found'.
const List<String> _connectionErrorNeedles = [
  'socketexception',
  'connectionerror',
  'connection error',
  'connection timed out',
  'connection timeout',
  'connection refused',
  'connection closed',
  'connection reset',
  'connection abort',
  'failed host lookup',
  'network is unreachable',
  'no address associated with',
  'socket is not connected',
  'timeoutexception',
  'xmlhttprequest', // web
];

/// True when [error] looks like a network/connection failure.
/// Single source of truth: also drives [connectionErrorMessage].
bool isConnectionError(Object? error) {
  if (error == null) return false;
  final s = error.toString().toLowerCase();
  for (final n in _connectionErrorNeedles) {
    if (s.contains(n)) return true;
  }
  return false;
}

/// Returns a localized message when [error] is one the user caused by a
/// setting rather than one the source caused, or `null` otherwise.
///
/// Checked BEFORE the connection needles: downloaded-only mode is a
/// deliberate choice, and reporting it as "no internet connection"
/// would send the user hunting for a problem that isn't there.
String? settingsErrorMessage(BuildContext context, Object? error) {
  final t = AppLocalizations.of(context);
  // Before the challenge/connection checks: a rate-limit is neither a
  // broken connection nor something the user can solve, and reporting it
  // as either sends them after the wrong thing.
  if (isCloudflareBlocked(error)) return t.errorCloudflareBlocked;
  if (error is DownloadedOnlyModeException) return t.errorDownloadedOnlyMode;
  // Not a connection problem and not the source misbehaving — the code
  // on disk changed. Saying so plainly is the only way the user can act
  // on it (reinstall), which a generic "source failed" would not be.
  if (error is UntrustedPluginException) return t.errorUntrustedPlugin;
  return null;
}

/// Returns a localized "no internet connection" message when [error]
/// looks like a network/connection failure, or `null` otherwise (so
/// the caller falls back to its own feature-specific message).
String? connectionErrorMessage(BuildContext context, Object? error) {
  final fromSettings = settingsErrorMessage(context, error);
  if (fromSettings != null) return fromSettings;
  if (!isConnectionError(error)) return null;
  final t = AppLocalizations.of(context);
  // "No internet" only when the device really looks offline. A reset,
  // refused, closed or timed-out connection happens while online — the
  // source (or something between) dropped it — and telling the user to
  // check their Wi-Fi then sends them the wrong way.
  final s = error.toString().toLowerCase();
  return _offlineNeedles.any(s.contains)
      ? t.errorNoConnection
      : t.errorSourceUnreachable;
}

/// The subset of [_connectionErrorNeedles] that means "this device is
/// offline": the name could not be resolved, or there is no route.
const List<String> _offlineNeedles = [
  'failed host lookup',
  'network is unreachable',
  'no address associated with',
  'socket is not connected',
];

/// Recovers the challenged URL from a Cloudflare error, or null when
/// [error] isn't a Cloudflare challenge. The interceptor wraps the
/// failure in a [CloudflareException] whose `toString()` embeds a stable
/// marker + the URL; by the time it reaches the UI it's usually been
/// re-wrapped in a PluginException string, so we parse the marker out of
/// the string form. Screens use this to swap the generic error for a
/// "Solve Cloudflare" affordance.
/// True when Cloudflare REFUSED the request — rate limited or banned.
///
/// Checked before the challenge path everywhere it matters: a block has
/// no puzzle, so offering the solve WebView for one opens a page that
/// can never succeed.
bool isCloudflareBlocked(Object? error) {
  if (error == null) return false;
  if (error is CloudflareBlockedException) return true;
  return error.toString().contains(CloudflareBlockedException.marker);
}

Uri? cloudflareUrlFromError(Object? error) {
  if (error == null) return null;
  // A block is not solvable — returning a URL here would put a "Solve
  // Cloudflare" button on it.
  if (isCloudflareBlocked(error)) return null;
  if (error is CloudflareException) return error.url;
  final s = error.toString();
  final idx = s.indexOf(CloudflareException.marker);
  if (idx < 0) return null;
  // Marker is followed by a space then the URL; take the next token.
  final rest = s.substring(idx + CloudflareException.marker.length).trim();
  final token = rest
      .split(RegExp(r'\s'))
      .firstWhere((t) => t.isNotEmpty, orElse: () => '');
  return Uri.tryParse(token);
}

/// True when [error] is a Cloudflare challenge.
bool isCloudflareError(Object? error) => cloudflareUrlFromError(error) != null;

/// True when [error] signals a genuinely BROKEN plugin — it threw, or
/// returned a malformed shape — as opposed to a network/Cloudflare
/// problem (which aren't the plugin's fault). Plugin failures surface as
/// a `PluginException` (reconstructed on the main isolate from the
/// worker's error), whose `toString()` starts with `PluginException(`.
/// We exclude connection + Cloudflare so a transient outage during a
/// scrape isn't mistaken for a broken plugin.
bool isPluginError(Object? error) {
  if (error == null) return false;
  if (isConnectionError(error)) return false;
  if (cloudflareUrlFromError(error) != null) return false;
  return error.toString().contains('PluginException');
}

/// Recovers the plugin id embedded in a `PluginException(<id>): …`
/// string, or null. Lets the broken-plugin banner offer "Disable" with
/// the right target without the screen having to thread its sourceId
/// through every error path.
String? pluginIdFromError(Object? error) {
  if (error == null) return null;
  final m = RegExp(r'PluginException\(([^)]+)\)').firstMatch(error.toString());
  final id = m?.group(1);
  return (id == null || id == '?' || id.isEmpty) ? null : id;
}

/// True when a plugin error will actually surface the Disable-source
/// banner — i.e. it's a plugin error AND we can recover an id to target.
/// Screens gate the cache-aware toast on `!isDisableablePluginError`
/// so a plugin error with NO recoverable id (e.g. the `?` sentinel from
/// a disposed-worker failure) still gets the toast instead of falling
/// between the two surfaces and showing nothing at all.
bool isDisableablePluginError(Object? error) =>
    isPluginError(error) && pluginIdFromError(error) != null;

/// A plugin error's own message — the words its source wrote for readers
/// ("NovelFire is not responding (error 522) — try again later", "this
/// link is from before the site moved — migrate the novel") — without the
/// layers of wrapping it picks up on its way from the worker isolate.
///
/// Null when nothing readable is left: a JavaScript engine error is a bug
/// in the plugin ("TypeError: cannot read property 'x' of undefined"),
/// and the app's own plugin-plumbing messages ("…expected an object",
/// "Plugin returned non-JSON…") are for logs, not readers. Shared by the
/// update-errors list and the broken-source banner, so both say the same.
String? pluginErrorDetail(Object error) {
  var s = error is PluginException ? error.message : error.toString();
  final pluginId = error is PluginException
      ? error.pluginId
      : pluginIdFromError(error);
  s = s.replaceFirst(RegExp(r'^PluginException\([^)]*\):\s*'), '');
  // `Exception: Exception: …` — one per rethrow across the isolate hop.
  while (s.startsWith('Exception: ')) {
    s = s.substring('Exception: '.length);
  }
  s = s.trim();
  // Sources tag their messages with their own id ("novelsparadise: …");
  // the screen already says which source it is.
  if (pluginId != null && s.startsWith('$pluginId:')) {
    s = s.substring(pluginId.length + 1).trim();
  }
  if (_jsEngineError.hasMatch(s) || _appPluginPlumbing.hasMatch(s)) {
    return null;
  }
  return s.isEmpty ? null : s;
}

final RegExp _jsEngineError = RegExp(
  r'^(TypeError|ReferenceError|SyntaxError|RangeError|InternalError|EvalError|URIError)\b',
);

/// The app's own messages about a plugin call going wrong — the plugin
/// worker and service write these, not the source (see plugin_service.dart
/// / plugin_worker.dart).
final RegExp _appPluginPlumbing = RegExp(
  r'^("\w+" (expected an|array item)|Plugin returned non-JSON|Could not start the plugin engine|The plugin engine was shut down|PluginWorker was disposed|Plugin runtime was disposed|Plugin source failed to load|Unknown (host method|DOM)|Plugin not installed$|Plugin is disabled$)',
);
