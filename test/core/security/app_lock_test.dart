// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// App lock.
//
// The failure modes here are asymmetric, so the tests are too:
//
//   * Failing OPEN (the app unlocks when it shouldn't) defeats the whole
//     feature silently.
//   * Failing CLOSED (the app stays locked) is visible and recoverable —
//     but locking someone out of their own library permanently is worse
//     than either, which is why "Never" must always be reachable and a
//     device with no credential must never accept a lock.
//
// The grace-period logic is a pure function precisely so it can be
// tested without a clock or a fingerprint sensor.

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/security/app_lock_gate.dart';
import 'package:novel/core/security/app_lock_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

void main() {
  final t0 = DateTime(2026, 5, 1, 12);

  group('shouldRelock', () {
    test('never means never, whatever the elapsed time', () {
      expect(
        shouldRelock(
          mode: AppLockMode.never,
          backgroundedAt: t0.subtract(const Duration(days: 1)),
          now: t0,
        ),
        isFalse,
      );
    });

    test('nothing to re-lock from means no re-lock', () {
      // Null used to mean "cold start, so lock". That overload caused an
      // unlock LOOP on real devices: the biometric prompt pauses the
      // host activity, so authenticating successfully immediately looked
      // like a fresh return and re-prompted, forever. Cold-start locking
      // is the gate's job now (see the AppLockGate group).
      for (final mode in AppLockMode.values) {
        expect(
          shouldRelock(mode: mode, backgroundedAt: null, now: t0),
          isFalse,
          reason: '$mode',
        );
      }
    });

    test('immediately relocks on any return', () {
      expect(
        shouldRelock(
          mode: AppLockMode.immediately,
          backgroundedAt: t0,
          now: t0,
        ),
        isTrue,
      );
    });

    test('a grace period tolerates a quick trip out of the app', () {
      // The point of the grace period: switching to a browser to look
      // something up should not cost a fingerprint on the way back.
      expect(
        shouldRelock(
          mode: AppLockMode.afterOneMinute,
          backgroundedAt: t0,
          now: t0.add(const Duration(seconds: 30)),
        ),
        isFalse,
      );
      expect(
        shouldRelock(
          mode: AppLockMode.afterOneMinute,
          backgroundedAt: t0,
          now: t0.add(const Duration(minutes: 1)),
        ),
        isTrue,
      );
      expect(
        shouldRelock(
          mode: AppLockMode.afterFiveMinutes,
          backgroundedAt: t0,
          now: t0.add(const Duration(minutes: 4)),
        ),
        isFalse,
      );
    });
  });

  group('mode persistence', () {
    late AppDatabase db;
    late AppSettingsService settings;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      settings = AppSettingsService(db);
    });
    tearDown(() => db.close());

    test('defaults to off', () async {
      expect(await settings.getAppLockMode(), AppLockMode.never);
      expect(await settings.getSecureScreen(), isFalse);
    });

    test('every mode round-trips', () async {
      for (final m in AppLockMode.values) {
        await settings.setAppLockMode(m);
        expect(await settings.getAppLockMode(), m);
      }
    });

    test('an unrecognised stored mode falls back to off', () async {
      // Falling back to LOCKED would strand the user behind a prompt
      // they never enabled.
      await settings.set(AppSettingKeys.appLockMode, 'sometimes');
      expect(await settings.getAppLockMode(), AppLockMode.never);
    });
  });

  group('AppLockGate', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Widget wrap(_FakeLock lock) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        appLockServiceProvider.overrideWithValue(lock),
      ],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AppLockGate(
          child: Scaffold(body: Text('MY SECRET LIBRARY')),
        ),
      ),
    );

    testWidgets('with the lock off, content shows and nothing is prompted', (
      tester,
    ) async {
      final lock = _FakeLock(succeeds: true);
      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();

      expect(find.text('MY SECRET LIBRARY'), findsOneWidget);
      expect(find.text('Waraq is locked'), findsNothing);
      // A user who never enabled this must never see a prompt.
      expect(lock.authCalls, 0);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('with the lock on, the cover hides content until unlocked', (
      tester,
    ) async {
      await AppSettingsService(db).setAppLockMode(AppLockMode.immediately);
      final lock = _FakeLock(succeeds: true);

      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();

      expect(lock.authCalls, 1);
      expect(find.text('Waraq is locked'), findsNothing);
      expect(find.text('MY SECRET LIBRARY'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('the prompt backgrounding the app does not re-lock it', (
      tester,
    ) async {
      // REGRESSION: on MIUI (and most Android builds) BiometricPrompt is
      // a separate window that drives the host activity through onPause.
      // The gate therefore sees paused->resumed around its OWN prompt.
      // If those are treated as the user leaving, "Immediately" can
      // never be satisfied and the app is impossible to open — which is
      // exactly what shipped and had to be fixed.
      await AppSettingsService(db).setAppLockMode(AppLockMode.immediately);
      final lock = _FakeLock(succeeds: true);
      lock.onAuthenticate = () {
        // What the real prompt does to us while it is on screen.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      };

      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();

      // ...and the resume that follows the user authenticating.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(lock.authCalls, 1, reason: 'prompted more than once');
      expect(find.text('MY SECRET LIBRARY'), findsOneWidget);
      expect(find.text('Waraq is locked'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('genuinely leaving the app DOES re-lock it', (tester) async {
      // The other half: the fix must not make the lock useless.
      await AppSettingsService(db).setAppLockMode(AppLockMode.immediately);
      final lock = _FakeLock(succeeds: true);

      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();
      expect(lock.authCalls, 1);
      expect(find.text('MY SECRET LIBRARY'), findsOneWidget);

      // No prompt in flight this time — a real trip to the home screen.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(lock.authCalls, 2, reason: 'did not re-lock on a real return');

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('a grace period survives a quick trip away', (tester) async {
      await AppSettingsService(db).setAppLockMode(AppLockMode.afterFiveMinutes);
      final lock = _FakeLock(succeeds: true);

      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();
      final afterStart = lock.authCalls;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      // Well inside five minutes, so no new prompt.
      expect(lock.authCalls, afterStart);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('a refused prompt leaves the app locked', (tester) async {
      // Failing CLOSED. A cancelled biometric must not be a way in.
      await AppSettingsService(db).setAppLockMode(AppLockMode.immediately);
      final lock = _FakeLock(succeeds: false);

      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();

      expect(find.text('Waraq is locked'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('the cover can be retried after a refusal', (tester) async {
      await AppSettingsService(db).setAppLockMode(AppLockMode.immediately);
      final lock = _FakeLock(succeeds: false);

      await tester.pumpWidget(wrap(lock));
      await tester.pumpAndSettle();
      expect(lock.authCalls, 1);

      lock.succeeds = true;
      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      expect(lock.authCalls, 2);
      expect(find.text('MY SECRET LIBRARY'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });

  group('secure screen', () {
    testWidgets('sends the flag to the platform on Android only', (
      tester,
    ) async {
      final calls = <bool>[];
      const channel = MethodChannel('test/secure');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'setSecure') {
              calls.add((call.arguments as Map)['enabled'] as bool);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final service = AppLockService(secureChannel: channel);

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await service.setSecureScreen(true);
      expect(calls, [true]);

      // Off Android there is no FLAG_SECURE equivalent, so the call is
      // skipped rather than failing — the setting simply isn't offered.
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await service.setSecureScreen(true);
      expect(calls, [true]);

      debugDefaultTargetPlatformOverride = null;
    });
  });
}

/// Stands in for the platform. `succeeds` is mutable so a test can
/// simulate a failed attempt followed by a successful retry.
class _FakeLock implements AppLockService {
  _FakeLock({required this.succeeds});

  bool succeeds;
  int authCalls = 0;
  final List<bool> secureCalls = [];

  /// Runs while the prompt is notionally on screen, so a test can
  /// reproduce what the real prompt does to the app's lifecycle.
  void Function()? onAuthenticate;

  @override
  Future<bool> canAuthenticate() async => true;

  @override
  Future<bool> authenticate(String reason) async {
    authCalls++;
    onAuthenticate?.call();
    return succeeds;
  }

  @override
  Future<void> setSecureScreen(bool enabled) async => secureCalls.add(enabled);
}
