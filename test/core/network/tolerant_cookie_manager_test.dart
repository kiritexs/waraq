// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// One unreadable Set-Cookie (raw Arabic text, JSON, a stray quote) used to
// fail the WHOLE request: dio_cookie_manager forgives HttpException but not
// the FormatException `dart:io` throws for those.
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/app_dio.dart';

void main() {
  test('keeps the readable cookies and skips the odd one', () async {
    final jar = CookieJar();
    final manager = TolerantCookieManager(jar);
    final uri = Uri.parse('https://example.test/page');
    final response = Response<dynamic>(
      requestOptions: RequestOptions(path: uri.toString()),
      statusCode: 200,
      headers: Headers.fromMap({
        HttpHeaders.setCookieHeader: [
          'session=abc; Path=/',
          'pref={"lang":"\u0639\u0631\u0628\u064a"}; Path=/',
        ],
      }),
    );

    await manager.saveCookies(response);

    final saved = await jar.loadForRequest(uri);
    expect(saved.map((c) => c.name), contains('session'));
    expect(saved.map((c) => c.name), isNot(contains('pref')));
  });
}
