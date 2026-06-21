// Pure Cloudflare-challenge detection.
//
// Cloudflare fronts most of our real sources (the kolnovel family in
// particular). When it decides a request looks like a bot it serves an
// interstitial "Just a moment…" / Turnstile challenge page instead of
// the real content — with HTTP 403 or 503 (and increasingly a 200 with
// the challenge body). The plugin then parses garbage and the user sees
// an empty / broken screen.
//
// This module ONLY decides "is this response a Cloudflare challenge?".
// It does no solving — that's the resolver's job, kept separate so the
// detection is a pure, exhaustively-testable function.
//
// Signals (any one is enough), strongest first:
//   1. `cf-mitigated: challenge` response header — the modern, explicit
//      signal Cloudflare adds to challenge responses.
//   2. A `server: cloudflare` header paired with a 403/503 status AND a
//      challenge marker in the body (status alone is too weak — plenty
//      of non-CF 403s exist).
//   3. Body markers from the challenge HTML itself, which Cloudflare has
//      shipped across its challenge-platform versions.

/// Lowercased body substrings that mark a Cloudflare challenge page.
/// These span the interstitial ("Just a moment…"), the legacy IUAM
/// ("Checking your browser"), and the Turnstile/challenge-platform
/// script tags.
const List<String> _challengeBodyMarkers = [
  'just a moment',
  'cf-browser-verification',
  'cf_chl_opt',
  'cf-challenge',
  'challenge-platform',
  '_cf_chl_',
  'checking your browser before accessing',
  'enable javascript and cookies to continue',
  'cdn-cgi/challenge-platform',
  'turnstile',
];

/// True when the response looks like a Cloudflare challenge rather than
/// real content.
///
/// [headers] is a case-insensitive name→values lookup (pass Dio's
/// `response.headers.map` or build one from any client). [body] is the
/// response body text (may be null when the caller only has headers).
bool isCloudflareChallenge({
  int? statusCode,
  Map<String, List<String>>? headers,
  String? body,
}) {
  final lowerHeaders = <String, String>{};
  if (headers != null) {
    headers.forEach((k, v) {
      lowerHeaders[k.toLowerCase()] = v.join(',').toLowerCase();
    });
  }

  // Signal 1: explicit cf-mitigated header.
  final mitigated = lowerHeaders['cf-mitigated'];
  if (mitigated != null && mitigated.contains('challenge')) return true;

  final isCfServer = (lowerHeaders['server'] ?? '').contains('cloudflare');
  final isChallengeStatus = statusCode == 403 || statusCode == 503;

  final lowerBody = body?.toLowerCase();
  final hasBodyMarker =
      lowerBody != null &&
      _challengeBodyMarkers.any((m) => lowerBody.contains(m));

  // Signal 2: CF server + challenge status + a body marker. Requiring
  // the body marker keeps us from flagging a genuine CF-fronted 403
  // (e.g. an actual auth failure on a CF site) as a challenge.
  if (isCfServer && isChallengeStatus && hasBodyMarker) return true;

  // Signal 3: an unambiguous body marker on a challenge status, even if
  // the server header was stripped/proxied. Bare 200s with a marker are
  // intentionally NOT matched here — too risky (a novel literally titled
  // "Just a Moment" would false-positive); they need the status signal.
  if (isChallengeStatus && hasBodyMarker) return true;

  return false;
}
