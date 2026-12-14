// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A fetch that re-validates the SSRF guard on every redirect hop.
//
// THE HOLE THIS CLOSES
// --------------------
// `pluginUrlRejectionReason` only ever saw the URL a plugin handed us.
// The shared Dio sets `followRedirects: true`, and dart:io's HttpClient
// walks the whole redirect chain BELOW the interceptor chain — so no
// interceptor and no guard ever observed an intermediate hop. A plugin
// could therefore request a perfectly ordinary public host it controls,
// have it answer `302 -> http://127.0.0.1:11434/` (or a LAN router, or
// 169.254.169.254), and the body of that internal response was handed
// straight back to plugin JS for exfiltration in a second request.
// `url_guard.dart` even says "redirects must be re-validated by the
// caller" — and none of the four callers did.
//
// The fix is to stop delegating redirects to HttpClient: follow them
// manually, one hop at a time, running the guard on each resolved
// Location before the next request goes out.
//
// Status-code semantics are preserved per caller: whatever
// `validateStatus` the caller passed is applied to the FINAL response, so
// swapping a `dio.request` for `guardedFetch` never changes when a call
// throws. (That matters: cover/icon fetches rely on a 404 throwing rather
// than saving an HTML error page as an image.)

import 'package:dio/dio.dart';

import 'url_guard.dart';
import 'vetted_connection.dart';

/// Thrown when a hop is refused by the guard, or the chain is too long.
class BlockedRedirectException implements Exception {
  BlockedRedirectException(this.reason, this.url);

  final String reason;
  final String url;

  @override
  String toString() => 'BlockedRedirectException($url): $reason';
}

/// Max hops before we give up — matches the Dio default we replace.
const int kMaxGuardedRedirects = 5;

/// Performs [dio.request] on [url], following redirects MANUALLY and
/// re-running [pluginUrlRejectionReason] on every hop.
Future<Response<T>> guardedFetch<T>(
  Dio dio,
  String url, {
  Object? data,
  Options? options,
  int maxRedirects = kMaxGuardedRedirects,
  Set<String> trustedHosts = const {},
  // Threaded through every hop, so a caller enforcing a deadline can
  // tear the request down rather than leave it reading in the
  // background. Redirects are followed manually here, so without this
  // a cancel would only ever reach the hop that happened to be in
  // flight.
  CancelToken? cancelToken,
}) async {
  var current = url;

  for (var hop = 0; hop <= maxRedirects; hop++) {
    // Lexical first — it is free and catches literal IPs in every
    // spelling — then DNS, which catches a NAME that resolves inward.
    // Both run on EVERY hop: a redirect is a new host.
    final rejection =
        pluginUrlRejectionReason(current, trustedHosts: trustedHosts) ??
        await resolvedHostRejectionReason(current, trustedHosts: trustedHosts);
    if (rejection != null) {
      throw BlockedRedirectException(rejection, current);
    }

    // While this hop is in flight, its connection must go to an address
    // that passes the same check — not whatever the host resolves to a
    // moment later (`vetted_connection.dart`, DNS rebinding). A host the
    // user named keeps its exemption here too.
    final host = Uri.parse(current.trim()).host.toLowerCase();
    final release = trustedHosts.contains(host)
        ? null
        : ConnectionVetting.require(host);

    final base = options ?? Options();
    final Response<T> response;
    try {
      response = await dio.request<T>(
        current,
        data: data,
        cancelToken: cancelToken,
        options: base.copyWith(
          // The whole point — never let HttpClient walk the chain for us.
          followRedirects: false,
          // Accept 3xx (and anything else) here so we can inspect it; the
          // caller's own rule is re-applied to the final response below.
          validateStatus: (s) => s != null && s < 600,
        ),
      );
    } finally {
      release?.call();
    }

    final code = response.statusCode ?? 0;
    final isRedirect = code >= 300 && code < 400;
    if (isRedirect) {
      final location = response.headers.value('location');
      // A redirect with no Location is malformed; hand it back and let
      // the caller's status rule decide.
      if (location != null && location.isNotEmpty) {
        try {
          // Resolves relative Locations against the CURRENT url, and
          // replaces outright for an absolute one.
          current = Uri.parse(current).resolve(location).toString();
        } catch (e) {
          throw BlockedRedirectException('Malformed redirect target', location);
        }
        continue;
      }
    }

    _applyCallerStatusRule(response, options);
    return response;
  }

  throw BlockedRedirectException(
    'Too many redirects (> $maxRedirects)',
    current,
  );
}

/// Re-applies the caller's `validateStatus` (or Dio's 2xx default when
/// they passed none) so `guardedFetch` throws exactly where the original
/// `dio.request` would have.
void _applyCallerStatusRule(Response<dynamic> response, Options? options) {
  final code = response.statusCode;
  // No status at all means the response was synthesised by an interceptor
  // (`handler.resolve`) rather than received over the wire — Dio skips
  // validation entirely in that case, so we do too. Preserving that keeps
  // interceptor-backed responses (the debug fixture interceptor, test
  // fakes) behaving exactly as they did before this wrapper existed. The
  // SSRF guard is about the URL, so nothing is weakened by this.
  if (code == null) return;
  final validate = options?.validateStatus;
  final ok = validate != null ? validate(code) : (code >= 200 && code < 300);
  if (ok) return;
  throw DioException.badResponse(
    statusCode: code,
    requestOptions: response.requestOptions,
    response: response,
  );
}
