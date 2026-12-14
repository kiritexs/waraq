// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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
///
/// NOT `challenge-platform` / `cdn-cgi/challenge-platform` / `turnstile`:
/// Cloudflare injects its bot-detection script into ordinary pages, and
/// sites put Turnstile on their own login forms, so a locked chapter's
/// 403 or a WordPress 503 was sent to "Solve" for a check that was never
/// there. Real challenge pages carry the markers below (and, today, the
/// `cf-mitigated: challenge` header).
const List<String> _challengeBodyMarkers = [
  'just a moment',
  'cf-browser-verification',
  'cf_chl_opt',
  'cf-challenge',
  '_cf_chl_',
  'checking your browser before accessing',
  'enable javascript and cookies to continue',
];

/// Lowercased body substrings that mark a Cloudflare BLOCK — the site
/// refusing you outright rather than asking you to prove you are human.
///
/// Deliberately separate from the challenge markers: a block has no
/// puzzle to solve, so offering "Solve Cloudflare" for one sends the
/// user into a WebView that can never succeed.
const List<String> _blockBodyMarkers = [
  'error 1015', // rate limited
  'you are being rate limited',
  'error 1020', // access denied (firewall rule)
  'sorry, you have been blocked',
  'error 1006', // access denied: your IP is banned
  'error 1007',
  'error 1008',
  'error 1010', // browser signature banned
  'this website is using a security service to protect itself',
];

/// True when the response is Cloudflare REFUSING the request — a
/// temporary rate-limit or an outright ban — rather than challenging it.
///
/// This existed nowhere, and its absence was not a cosmetic gap. A ban
/// arrives as HTTP 429 with an "Error 1015" page, and neither the status
/// nor the wording matches anything [isCloudflareChallenge] looks for —
/// it only treats 403/503 with challenge markers as Cloudflare. So the
/// ban page was handed to the plugin as though it were the real page,
/// parsed, and rendered AS THE CHAPTER. Downloading while blocked wrote
/// it to disk as the chapter's text.
///
/// A Cloudflare fingerprint is REQUIRED before any body marker counts.
/// Phrases like "you have been blocked" appear in real novels, and
/// mistaking a chapter for a ban is as bad as the reverse.
bool isCloudflareBlock({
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

  // `cf-ray` is present on every response Cloudflare serves; `server`
  // can be rewritten by an intermediary, so either counts.
  final isCf =
      (lowerHeaders['server'] ?? '').contains('cloudflare') ||
      lowerHeaders.containsKey('cf-ray');
  if (!isCf) return false;

  // An explicit mitigation that is not a challenge.
  final mitigated = lowerHeaders['cf-mitigated'];
  if (mitigated != null &&
      mitigated.isNotEmpty &&
      !mitigated.contains('challenge')) {
    return true;
  }

  // 429 FROM CLOUDFLARE is rate limiting, whatever the body says.
  if (statusCode == 429) return true;

  final lowerBody = body?.toLowerCase();
  if (lowerBody == null) return false;
  final hasBlockMarker = _blockBodyMarkers.any(lowerBody.contains);
  // A block page is served with a refusal status. Requiring one keeps a
  // 200-OK chapter that quotes the wording from being thrown away.
  final isRefusalStatus =
      statusCode == 403 || statusCode == 429 || statusCode == 503;
  return hasBlockMarker && isRefusalStatus;
}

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
