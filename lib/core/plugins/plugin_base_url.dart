// Reading a plugin's declared `baseUrl` out of its source.
//
// Every plugin in the contract (ARCHITECTURE.md §5) declares
// `baseUrl: '<url>'` as a literal, so a regex over the JS is enough and
// costs nothing — the alternative is booting the QuickJS runtime for
// every row of a list, or a schema column that would have to be
// backfilled for every already-installed plugin.
//
// Both functions return null rather than guessing when the value is
// computed at runtime instead of written as a literal. Callers show the
// source without a site line; nothing breaks.

/// The `baseUrl` literal declared in [jsCode], or null.
String? baseUrlFromJs(String jsCode) {
  final m = RegExp(r'''baseUrl\s*:\s*['"]([^'"]+)['"]''').firstMatch(jsCode);
  return m?.group(1);
}

/// The bare host of [jsCode]'s `baseUrl` — `novelbin.com`, not
/// `https://novelbin.com/`.
///
/// This is what goes under a source's name in Browse: the user is
/// picking where to read FROM, and the site is the thing they recognise
/// and the thing that gets blocked, rate-limited or Cloudflare-walled.
/// `www.` is dropped because it is never the distinguishing part.
String? hostFromJs(String jsCode) {
  final raw = baseUrlFromJs(jsCode);
  if (raw == null || raw.isEmpty) return null;
  final host = Uri.tryParse(raw)?.host;
  if (host == null || host.isEmpty) return null;
  return host.startsWith('www.') ? host.substring(4) : host;
}
