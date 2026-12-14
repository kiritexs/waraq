// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where files go — and, on Android, the only permission Waraq asks for.
//
// THIS IS THE PERMISSION STEP
// ---------------------------
// Waraq declares no runtime Android permissions: no notifications, no
// battery exemption, no storage permission. The one grant it needs is
// the persisted SAF tree URI the system picker hands back, and that
// grant IS this folder choice. Presenting it as "storage" rather than
// as an abstract permission is not a simplification — it is what the
// system dialog actually asks, and naming it anything else would leave
// the user hunting for a permission screen that does not exist.
//
// WHY IT CAN BLOCK, AND WHY IT CAN BE SKIPPED
// -------------------------------------------
// Nothing can be written on Android until the grant exists — downloads,
// backups and the local source all fail silently without it, which is
// exactly the invisible-failure class this app keeps having to fix. So
// the primary button waits for a folder.
//
// But a first launch that dead-ends at a system picker is unrecoverable
// if the picker misbehaves, and folder pickers on some OEM Android
// builds do. "Set this up later" is the escape hatch, and it states
// plainly what stays broken rather than pretending skipping is free.
// Mihon hard-blocks the equivalent step; this is a deliberate
// divergence.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../widgets/app_toast.dart';
import '../../../downloads/data/storage_location_service.dart';
import 'onboarding_step.dart';

/// The saved root, live. Null until a folder has been chosen.
final storageRootProvider = FutureProvider<String?>(
  (ref) => ref.watch(storageLocationServiceProvider).savedRoot(),
);

/// Set when the user chooses "later" — session-only, because the point
/// is to let them past this screen once, not to remember forever that
/// they declined.
final storageSkippedProvider = StateProvider<bool>((ref) => false);

/// The step's gate: satisfied anywhere a folder is not required, and on
/// Android once one is chosen or explicitly deferred.
final storageStepReadyProvider = Provider<bool>((ref) {
  final service = ref.watch(storageLocationServiceProvider);
  if (!service.requiresPicker) return true;
  if (ref.watch(storageSkippedProvider)) return true;
  return ref.watch(storageRootProvider).valueOrNull != null;
});

class StorageStep extends OnboardingStep {
  const StorageStep();

  @override
  String title(AppLocalizations t) => t.onboardingStorageTitle;

  @override
  String body(AppLocalizations t) =>
      // The Android copy explains a grant that does not exist anywhere
      // else; showing it on desktop would describe a dialog that never
      // appears.
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
      ? t.onboardingStorageBodyAndroid
      : t.onboardingStorageBodyDesktop;

  @override
  ProviderListenable<bool> get canAdvance => storageStepReadyProvider;

  @override
  String? blockedReason(AppLocalizations t) => t.onboardingStorageNextHint;

  @override
  Widget build(BuildContext context) => const _StorageBody();
}

class _StorageBody extends ConsumerStatefulWidget {
  const _StorageBody();

  @override
  ConsumerState<_StorageBody> createState() => _StorageBodyState();
}

class _StorageBodyState extends ConsumerState<_StorageBody> {
  bool _picking = false;

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final picked = await ref
          .read(storageLocationServiceProvider)
          .pick(dialogTitle: t.onboardingStorageChoose);
      if (picked == null) return; // cancelled — not an error
      // The store is built from the root, so it has to be rebuilt before
      // anything reads it.
      ref.invalidate(chapterStoreProvider);
      ref.invalidate(storageRootProvider);
    } catch (_) {
      if (!mounted) return;
      messenger?.showErrorToast(t.onboardingStorageFailed);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final service = ref.watch(storageLocationServiceProvider);
    final root = ref.watch(storageRootProvider).valueOrNull;
    final skipped = ref.watch(storageSkippedProvider);
    final needsPick = service.requiresPicker;
    final chosen = root != null;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        _LocationCard(chosen: chosen || !needsPick),
        const SizedBox(height: AppSpacing.lg),
        if (service.supportsPicker)
          FilledButton.icon(
            onPressed: _picking ? null : _pick,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: _picking
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.folder_open_outlined, size: 18),
            label: Text(
              chosen ? t.onboardingStorageChange : t.onboardingStorageChoose,
            ),
          ),
        // The escape hatch appears only where the step actually blocks,
        // and only until it is satisfied — offering "later" next to a
        // folder that is already chosen is noise.
        if (needsPick && !chosen) ...[
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: TextButton(
              onPressed: skipped
                  ? null
                  : () =>
                        ref.read(storageSkippedProvider.notifier).state = true,
              child: Text(t.onboardingStorageSkip),
            ),
          ),
          if (skipped)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                t.onboardingStorageSkipNote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.tertiary,
                  height: 1.4,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// Shows the folder that will be used, or that none is set yet.
class _LocationCard extends ConsumerWidget {
  const _LocationCard({required this.chosen});

  final bool chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final service = ref.watch(storageLocationServiceProvider);
    // Re-read whenever the root changes, so the path updates the moment
    // the picker returns.
    ref.watch(storageRootProvider);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: chosen ? scheme.primaryContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: chosen ? scheme.primary : scheme.outlineVariant,
          width: chosen ? 1.4 : 0.6,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            chosen ? Icons.check_circle : Icons.folder_outlined,
            size: 20,
            color: chosen ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: FutureBuilder<String>(
              future: service.displayLocation(),
              builder: (context, snapshot) {
                final fg = chosen
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chosen
                          ? t.onboardingStorageChosen
                          : t.onboardingStorageNone,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                    if (snapshot.hasData && snapshot.data!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        snapshot.data!,
                        // A path is not prose: under Arabic it would
                        // otherwise mirror into nonsense.
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: fg.withValues(alpha: 0.8),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
