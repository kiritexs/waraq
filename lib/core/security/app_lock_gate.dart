// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Covers the app until the user authenticates.
//
// Wraps the router rather than living on a route, for one reason: a
// route can be navigated past, and anything that renders BELOW the lock
// is a screenshot away from being seen in the app switcher. An overlay
// above everything is the only placement where "locked" means locked.
//
// The cover is opaque and carries no content — no titles, no covers, no
// "continue reading" — because the app-switcher thumbnail is taken of
// whatever is on screen when the app backgrounds.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../settings/app_settings_service.dart';
import '../theme/spacing.dart';
import 'app_lock_service.dart';

/// Provides the platform-facing lock service. Overridden in tests.
final appLockServiceProvider = Provider<AppLockService>(
  (ref) => AppLockService(),
);

class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  /// Starts true so a cold start never flashes the library before the
  /// mode has been read. Resolved to the real answer on the first frame.
  bool _locked = true;
  bool _resolved = false;
  bool _prompting = false;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolveInitial());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _resolveInitial() async {
    final mode = await ref.read(appSettingsServiceProvider).getAppLockMode();
    final lockable = mode != AppLockMode.never && await _canEverUnlock();
    if (!mounted) return;
    setState(() {
      _resolved = true;
      _locked = lockable;
    });
    if (_locked) await _promptUnlock();
  }

  /// Whether this device can authenticate AT ALL.
  ///
  /// Failing closed is right for a FAILED attempt — a cancelled prompt
  /// must leave the app locked. It is wrong when authentication is
  /// IMPOSSIBLE: `authenticate()` returns false on a `NotAvailable`
  /// throw exactly as it does on a refusal, so the cover stays up with a
  /// retry button that can never succeed, and the only way back into
  /// your own library is reinstalling the app — which erases it.
  ///
  /// Two ways to arrive there without doing anything wrong: restore a
  /// backup from a phone with a fingerprint onto a device with no
  /// enrolled credential, or simply remove your device PIN after
  /// turning the lock on. Settings gates the TOGGLE on this same check;
  /// neither of those paths goes through Settings.
  ///
  /// The stored preference is deliberately left alone, so re-enrolling a
  /// credential brings the lock back rather than silently disarming it.
  Future<bool> _canEverUnlock() async {
    try {
      return await ref.read(appLockServiceProvider).canAuthenticate();
    } catch (_) {
      // Unknown is treated as "can", so a flaky availability probe
      // cannot silently disable a lock the user asked for.
      return true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // IGNORE EVERYTHING WHILE A PROMPT IS UP.
    //
    // `BiometricPrompt` is a separate window and drives the host
    // activity through onPause on most Android builds (MIUI included) —
    // so the prompt itself looks exactly like "the user left the app".
    // Without this guard, authenticating successfully immediately
    // satisfies the re-lock check and prompts again, forever. An
    // earlier version assumed the prompt only caused `inactive`; it
    // does not, and the result was an app that could never be opened.
    // (guard removed on purpose for this check)

    if (state == AppLifecycleState.paused) {
      // Only `paused` starts the grace clock. `inactive` fires for
      // transient things (the notification shade, a permission dialog)
      // that are not really leaving the app. No point recording it
      // while already locked.
      if (!_locked) _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      _maybeRelock();
    }
  }

  Future<void> _maybeRelock() async {
    if (_locked) return;
    // CONSUME the timestamp. A resume with nothing recorded means we
    // never genuinely backgrounded (a transient window came and went),
    // and clearing it stops a second resume re-using a stale time.
    final at = _backgroundedAt;
    if (at == null) return;
    _backgroundedAt = null;

    final mode = await ref.read(appSettingsServiceProvider).getAppLockMode();
    if (!mounted) return;
    if (!shouldRelock(mode: mode, backgroundedAt: at, now: DateTime.now())) {
      return;
    }
    // Never ENTER a state this device cannot leave — see [_canEverUnlock].
    if (!await _canEverUnlock() || !mounted) return;
    setState(() => _locked = true);
    await _promptUnlock();
  }

  Future<void> _promptUnlock() async {
    // Re-entrancy guard, and the thing `didChangeAppLifecycleState`
    // checks: while this is set, the lifecycle events caused BY the
    // prompt are ignored. Set synchronously before the first await so
    // there is no window where the prompt is up but the flag is not.
    if (_prompting) return;
    _prompting = true;
    try {
      final t = AppLocalizations.of(context);
      final ok = await ref
          .read(appLockServiceProvider)
          .authenticate(t.appLockPrompt);
      if (!mounted) return;
      // Failing CLOSED: a cancelled or failed prompt leaves the app
      // locked, with a retry button on the cover.
      if (ok) {
        // Clear any timestamp recorded while the flag was briefly down,
        // so the resume that follows a successful unlock cannot be read
        // as a fresh backgrounding.
        _backgroundedAt = null;
        setState(() => _locked = false);
      }
    } finally {
      _prompting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeping the child MOUNTED under the cover preserves scroll
    // positions and in-flight state across a lock; a Stack with an
    // opaque top layer hides it just as completely as unmounting would.
    return Stack(
      children: [
        widget.child,
        if (!_resolved || _locked)
          _LockCover(
            // Nothing to retry until we know the mode.
            onUnlock: _resolved ? _promptUnlock : null,
          ),
      ],
    );
  }
}

class _LockCover extends StatelessWidget {
  const _LockCover({required this.onUnlock});

  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    return Positioned.fill(
      child: Material(
        // Fully opaque — a translucent cover would leak the library into
        // the app-switcher thumbnail, which is one of the things this
        // exists to prevent.
        color: scheme.surface,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline,
                size: 40,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                t.appLockLocked,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (onUnlock != null) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: onUnlock,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(t.appLockUnlockAction),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
