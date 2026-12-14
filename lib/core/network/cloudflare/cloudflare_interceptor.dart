// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Dio interceptor: pins the solved User-Agent + detects challenges.
//
// Two jobs:
//   onRequest  — if the request's host was previously solved, override
//                the `User-Agent` header with the pinned one so the
//                replayed `cf_clearance` cookie stays valid (CF binds the
//                cookie to the UA that solved it).
//   onResponse — if the response IS a Cloudflare challenge, reject the
//                request with a `CloudflareException`. (Plugin requests
//                use `validateStatus: (s) => s < 600`, so a 403/503
//                challenge arrives here, not in onError.)
//   onError    — cover the cover-image / default-validateStatus path,
//                where a 403/503 challenge surfaces as a DioException
//                whose `.response` carries the challenge body.
//
// Detection is FAST — no solving here. Solving needs UI + can take
// longer than the worker's invocation/host-call timeouts, so it runs in
// the UI layer (see `cloudflare_exception.dart`).

import 'package:dio/dio.dart';

import 'cloudflare_detector.dart';
import 'cloudflare_exception.dart';
import 'cloudflare_store.dart';

class CloudflareInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final ua = CloudflareStore.instance.userAgentFor(options.uri.host);
    if (ua != null && ua.isNotEmpty) {
      // Override whatever default/plugin UA was set — the pinned one is
      // the only value the host's cf_clearance cookie is valid for.
      options.headers['User-Agent'] = ua;
    }
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    // Blocks are checked FIRST. A 429 rate-limit page can carry the
    // word "turnstile" in its boilerplate, and reporting a ban as a
    // solvable challenge is the worse error of the two.
    if (_isBlocked(response)) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: CloudflareBlockedException(response.requestOptions.uri),
        ),
        true,
      );
      return;
    }
    if (_isChallenge(response)) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: CloudflareException(response.requestOptions.uri),
        ),
        // true → continue the error chain so downstream onError handlers
        // (logging, retry) see it. Retry correctly ignores it (not
        // transient), logging records it.
        true,
      );
      return;
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Already wrapped (e.g. re-entrant) — pass through untouched.
    if (err.error is CloudflareException ||
        err.error is CloudflareBlockedException) {
      handler.next(err);
      return;
    }
    final response = err.response;
    if (response != null && _isBlocked(response)) {
      handler.next(
        DioException(
          requestOptions: err.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: CloudflareBlockedException(err.requestOptions.uri),
        ),
      );
      return;
    }
    if (response != null && _isChallenge(response)) {
      handler.next(
        DioException(
          requestOptions: err.requestOptions,
          response: response,
          type: DioExceptionType.badResponse,
          error: CloudflareException(err.requestOptions.uri),
        ),
      );
      return;
    }
    handler.next(err);
  }

  bool _isChallenge(Response<dynamic> response) {
    final data = response.data;
    String? body;
    if (data is String) {
      body = data;
    } else if (data is List<int> && data.isNotEmpty) {
      // Bytes responses (e.g. cover image fetches use ResponseType.bytes):
      // a CF challenge still ships as small HTML. Decode a bounded prefix
      // (latin1 is lossless for ASCII markers) so a challenge on a
      // non-HTML request is still detected instead of treated as a plain
      // error. Cap at 64 KB — challenge pages are tiny; a real image's
      // leading bytes won't contain the markers.
      final take = data.length < 65536 ? data.length : 65536;
      try {
        body = String.fromCharCodes(data, 0, take);
      } catch (_) {
        body = null;
      }
    }
    return isCloudflareChallenge(
      statusCode: response.statusCode,
      headers: response.headers.map,
      body: body,
    );
  }

  bool _isBlocked(Response<dynamic> response) => isCloudflareBlock(
    statusCode: response.statusCode,
    headers: response.headers.map,
    body: _bodyText(response),
  );

  /// Body as text for detection, sharing the bounded byte decode with
  /// [_isChallenge] so the two cannot disagree about what they read.
  static String? _bodyText(Response<dynamic> response) {
    final data = response.data;
    if (data is String) return data;
    if (data is List<int> && data.isNotEmpty) {
      final take = data.length < 65536 ? data.length : 65536;
      try {
        return String.fromCharCodes(data, 0, take);
      } catch (_) {
        return null;
      }
    }
    return null;
  }
}
