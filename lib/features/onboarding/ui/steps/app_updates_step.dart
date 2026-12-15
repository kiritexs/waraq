// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Android only: the permission Waraq needs to install its own updates
// ("Install unknown apps"). Asked at setup because otherwise the first
// update stops halfway, sending the user to Android's settings just as
// they wanted the new version.
//
// Unlike notifications it is not a dialog: Android shows a settings page,
// and the user comes back by pressing Back. So the answer is read again
// whenever the app returns to the front. It never blocks: without it,
// updates still work and the About screen asks when one is ready.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/app_update/release_keys.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../app_update/data/app_update_controller.dart';
import 'onboarding_step.dart';
import 'step_parts.dart';

class AppUpdatesStep extends OnboardingStep {
  const AppUpdatesStep();

  @override
  String title(AppLocalizations t) => t.onboardingAppUpdatesTitle;

  @override
  String body(AppLocalizations t) => t.onboardingAppUpdatesBody;

  @override
  Widget build(BuildContext context) => const _AppUpdatesBody();
}

/// Android, with updates on. Elsewhere there is nothing to allow.
bool get appUpdatesAskable =>
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android &&
    trustedReleaseKeys().isNotEmpty;

class _AppUpdatesBody extends ConsumerStatefulWidget {
  const _AppUpdatesBody();

  @override
  ConsumerState<_AppUpdatesBody> createState() => _AppUpdatesBodyState();
}

class _AppUpdatesBodyState extends ConsumerState<_AppUpdatesBody> {
  late final AppLifecycleListener _lifecycle;

  /// Android's answer: true allowed, false not (yet), null when it doesn't
  /// apply to this copy.
  bool? _allowed;
  bool _known = false;

  /// Whether the user went to Android's page from here: "not allowed"
  /// reads differently before and after.
  bool _asked = false;
  bool _opening = false;

  /// Orders the reads: a slow one never overwrites a newer answer.
  int _read = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final read = ++_read;
    final allowed = await ref.read(selfUpdaterProvider).installAllowed();
    if (!mounted || read != _read) return;
    setState(() {
      _allowed = allowed;
      _known = true;
    });
  }

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      await ref.read(selfUpdaterProvider).openInstallSettings();
      if (mounted) setState(() => _asked = true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        StepInfoCard(
          heading: t.onboardingAppUpdatesWhatFor,
          lines: [
            StepInfoLine(
              icon: Icons.system_update_outlined,
              text: t.onboardingAppUpdatesDownload,
            ),
            StepInfoLine(
              icon: Icons.verified_user_outlined,
              text: t.onboardingAppUpdatesSigned,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (!_known)
          const SizedBox.shrink()
        else if (_allowed == true)
          StepResult(
            icon: Icons.check_circle,
            text: t.onboardingAppUpdatesGranted,
            color: scheme.primary,
          )
        else if (_allowed == null)
          StepResult(
            icon: Icons.open_in_new,
            text: t.onboardingAppUpdatesUnavailable,
            color: scheme.onSurfaceVariant,
          )
        else ...[
          if (_asked) ...[
            StepResult(
              icon: Icons.info_outline,
              text: t.onboardingAppUpdatesDenied,
              color: scheme.tertiary,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          FilledButton.icon(
            onPressed: _opening ? null : _open,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: _opening
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.install_mobile_outlined, size: 18),
            label: Text(t.onboardingAppUpdatesAllow),
          ),
        ],
      ],
    );
  }
}
