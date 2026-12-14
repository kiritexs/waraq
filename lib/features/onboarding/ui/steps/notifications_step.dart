// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The permission step that did not exist until there was a permission.
//
// When first-run setup was built, Waraq asked the OS for nothing at all
// and the storage folder was the only grant involved. Notifications
// changed that: POST_NOTIFICATIONS is a real Android 13+ runtime
// permission, and it is the one thing here worth asking for at setup
// rather than at the moment of use — the moment of use is a background
// sweep the user is not watching, so asking then means asking never.
//
// It never blocks. A denied notification permission costs the user
// nothing except the notifications, and the app says what those would
// have been rather than treating the refusal as a problem to nag about.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/notifications/notification_service.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'onboarding_step.dart';

class NotificationsStep extends OnboardingStep {
  const NotificationsStep();

  @override
  String title(AppLocalizations t) => t.onboardingNotificationsTitle;

  @override
  String body(AppLocalizations t) => t.onboardingNotificationsBody;

  @override
  Widget build(BuildContext context) => const _NotificationsBody();
}

/// Where the platform can even be asked. Desktop has no runtime grant,
/// so the step is skipped there entirely rather than showing a button
/// that resolves instantly to "allowed".
bool get notificationsAskable =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class _NotificationsBody extends ConsumerStatefulWidget {
  const _NotificationsBody();

  @override
  ConsumerState<_NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends ConsumerState<_NotificationsBody> {
  /// null = not asked yet, which is a different state from denied and
  /// reads differently on screen.
  bool? _granted;
  bool _asking = false;

  Future<void> _ask() async {
    if (_asking) return;
    setState(() => _asking = true);
    try {
      final service = ref.read(notificationServiceProvider);
      await service.init();
      final ok = await service.request();
      if (mounted) setState(() => _granted = ok);
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        // Say what will actually arrive BEFORE asking. A permission
        // dialog with no stated purpose is the one people decline by
        // reflex, and on Android 13+ a decline is close to final.
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: scheme.outlineVariant, width: 0.6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.onboardingNotificationsWhatFor,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _Line(
                icon: Icons.auto_stories_outlined,
                text: t.onboardingNotificationsNewChapters,
              ),
              const SizedBox(height: AppSpacing.sm),
              _Line(
                icon: Icons.download_outlined,
                text: t.onboardingNotificationsProgress,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        if (_granted == true)
          _Result(
            icon: Icons.check_circle,
            text: t.onboardingNotificationsGranted,
            color: scheme.primary,
          )
        else if (_granted == false)
          _Result(
            icon: Icons.notifications_off_outlined,
            text: t.onboardingNotificationsDenied,
            color: scheme.tertiary,
          )
        else
          FilledButton.icon(
            onPressed: _asking ? null : _ask,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: _asking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.notifications_active_outlined, size: 18),
            label: Text(t.onboardingNotificationsAllow),
          ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: color, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
