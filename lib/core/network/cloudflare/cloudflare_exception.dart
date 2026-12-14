// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Typed marker for a Cloudflare-challenge failure.
//
// The interceptor wraps a detected challenge in this and rejects the
// Dio request with it as `DioException.error`. It then bubbles through
// the worker bridge (stringified into a PluginException) and is
// recognised at the UI layer via `cloudflareUrlFromError(...)`, which
// swaps in a "Solve Cloudflare" affordance instead of the generic error.
//
// Solving does NOT happen inside the request (the worker's 60 s invocation
// / 30 s host-call timeouts — a manual cookie-paste solve takes longer than
// both). Detection is fast; the solve runs in the UI with a real
// BuildContext, then the screen retries.

class CloudflareException implements Exception {
  CloudflareException(this.url);

  /// The URL that returned the challenge. The solver opens this (browser
  /// / WebView) and scopes the resulting cookie to its host.
  final Uri url;

  /// A stable, greppable marker embedded in `toString()` so the string
  /// survives the worker→main PluginException wrapping and can be
  /// re-detected at the UI layer. The URL is appended so the UI can
  /// recover the host to solve.
  static const String marker = '__CLOUDFLARE_CHALLENGE__';

  @override
  String toString() => '$marker $url';
}

/// Cloudflare REFUSING the request — rate limited or banned.
///
/// Separate from [CloudflareException] because the two need opposite
/// affordances. A challenge is solvable and the UI offers a WebView; a
/// block is not, and offering one sends the user into a page that can
/// never succeed. Waiting is the only remedy.
///
/// Before this existed a block was not recognised as Cloudflare at all,
/// so the refusal page reached the plugin as though it were content and
/// was rendered as the chapter.
class CloudflareBlockedException implements Exception {
  CloudflareBlockedException(this.url);

  final Uri url;

  /// Greppable marker, same trick as [CloudflareException.marker]: the
  /// error crosses the worker->main boundary as a string.
  static const String marker = '__CLOUDFLARE_BLOCKED__';

  @override
  String toString() => '$marker $url';
}
