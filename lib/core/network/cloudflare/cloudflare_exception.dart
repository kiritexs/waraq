// Typed marker for a Cloudflare-challenge failure.
//
// The interceptor wraps a detected challenge in this and rejects the
// Dio request with it as `DioException.error`. It then bubbles through
// the worker bridge (stringified into a PluginException) and is
// recognised at the UI layer via `cloudflareUrlFromError(...)`, which
// swaps in a "Solve Cloudflare" affordance instead of the generic error.
//
// Solving does NOT happen inside the request (see ARCHITECTURE.md §8 +
// the worker's 60 s invocation / 30 s host-call timeouts — a manual
// cookie-paste solve takes longer than both). Detection is fast; the
// solve runs in the UI with a real BuildContext, then the screen retries.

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
