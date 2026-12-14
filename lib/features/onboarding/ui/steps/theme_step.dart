// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Theme — the same picker as Settings → Appearance: mode, the colour
// themes as previews drawn in their own colours, and pure black.

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/spacing.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../widgets/theme_picker.dart';
import 'onboarding_step.dart';

class ThemeStep extends OnboardingStep {
  const ThemeStep();

  @override
  String title(AppLocalizations t) => t.onboardingThemeTitle;

  @override
  String body(AppLocalizations t) => t.onboardingThemeBody;

  @override
  Widget build(BuildContext context) => const _ThemeBody();
}

class _ThemeBody extends StatelessWidget {
  const _ThemeBody();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xl),
    // The step already pads its content.
    children: const [ThemePicker(inset: 0)],
  );
}
