// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The manual Cloudflare screen needs only the cookie: an empty User-Agent
// field means the app's own (Settings → Advanced).
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/network/cloudflare/cloudflare_cookie_service.dart';
import 'package:novel/core/network/cloudflare/cloudflare_store.dart';
import 'package:novel/core/network/network_providers.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/cloudflare/ui/cloudflare_solve_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers like the site would: through, or Cloudflare's challenge.
class _Site implements HttpClientAdapter {
  _Site({required this.challenged});

  final bool challenged;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => challenged
      ? ResponseBody.fromString(
          '<html><title>Just a moment...</title>_cf_chl_opt</html>',
          403,
          headers: {
            'cf-mitigated': ['challenge'],
            'server': ['cloudflare'],
          },
        )
      : ResponseBody.fromString('{"items":[]}', 200);
}

void main() {
  final url = Uri.parse('https://chikari.moe/');
  const appUa = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) Test/1.0';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CloudflareStore.instance.resetForTest();
  });
  tearDown(() => CloudflareStore.instance.resetForTest());

  testWidgets('saves with only the cookie, pinning the app\'s User-Agent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await AppSettingsService(db).setUserAgent(appUa);
    final jar = CookieJar();
    final service = CloudflareCookieService(
      dio: Dio()..httpClientAdapter = _Site(challenged: false),
      cookieJar: jar,
    );
    bool? popped;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          cloudflareCookieServiceProvider.overrideWith((ref) async => service),
        ],
        child: MaterialApp(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    popped = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => CloudflareSolveScreen(url: url),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'abc123');
    await tester.tap(find.text('Save & retry'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    expect(popped, isTrue);
    final cookies = await jar.loadForRequest(url);
    expect(cookies.firstWhere((c) => c.name == 'cf_clearance').value, 'abc123');
    expect(CloudflareStore.instance.userAgentFor(url.host), appUa);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a refused cookie keeps the screen open and drops the pin', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final service = CloudflareCookieService(
      dio: Dio()..httpClientAdapter = _Site(challenged: true),
      cookieJar: CookieJar(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          cloudflareCookieServiceProvider.overrideWith((ref) async => service),
        ],
        child: MaterialApp(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CloudflareSolveScreen(url: url),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Pasted the way DevTools copies it.
    await tester.enterText(
      find.byType(TextField).first,
      'cf_clearance=abc123; path=/; domain=.chikari.moe',
    );
    await tester.enterText(find.byType(TextField).at(1), 'Mozilla/5.0 Test');
    await tester.tap(find.text('Save & retry'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    // Still here, saying the check failed; nothing left pinned.
    expect(find.byType(CloudflareSolveScreen), findsOneWidget);
    expect(CloudflareStore.instance.userAgentFor(url.host), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('a pasted cookie is cut down to its value', () {
    expect(cleanClearanceInput('abc'), 'abc');
    expect(cleanClearanceInput(' "abc" '), 'abc');
    expect(cleanClearanceInput('cf_clearance=abc; path=/'), 'abc');
    expect(cleanClearanceInput('CF_CLEARANCE=abc;domain=.x.com'), 'abc');
  });
}
