// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// One step of first-run setup.
//
// A step owns its own copy and its own gating rule. `canAdvance` is a
// PROVIDER rather than a getter so a step whose completeness depends on
// stored state — the storage folder — reports it live: the user leaves
// for the system picker, comes back, and the button is already enabled
// without the flow having to know that happened.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/generated/app_localizations.dart';

abstract class OnboardingStep {
  const OnboardingStep();

  String title(AppLocalizations t);

  String body(AppLocalizations t);

  /// Whether the primary button is enabled on this step. Most steps
  /// return a constant true — a step that cannot be completed wrongly
  /// should not be blocking anyone.
  ProviderListenable<bool> get canAdvance => alwaysAdvance;

  /// What the user still has to do, shown while [canAdvance] is false.
  /// A step that can block should say why.
  String? blockedReason(AppLocalizations t) => null;

  Widget build(BuildContext context);
}

/// Shared constant for the steps that never block.
final alwaysAdvance = Provider<bool>((ref) => true);
