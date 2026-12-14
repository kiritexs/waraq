// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Language, first.
//
// It leads the flow because it changes the three screens after it. Ask
// about the folder in English and then switch to Arabic at the end and
// the user has read the important explanation in a language they may
// not want; ask first and the rest of setup arrives already correct,
// right-to-left included.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings_service.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../widgets/app_icon.dart';
import 'choice_tile.dart';
import 'onboarding_step.dart';

class LanguageStep extends OnboardingStep {
  const LanguageStep();

  @override
  String title(AppLocalizations t) => t.onboardingLanguageTitle;

  @override
  String body(AppLocalizations t) => t.onboardingLanguageBody;

  @override
  Widget build(BuildContext context) => const _LanguageBody();
}

class _LanguageBody extends ConsumerWidget {
  const _LanguageBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final current = ref.watch(appLocaleProvider).valueOrNull;
    final settings = ref.read(appSettingsServiceProvider);

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        ChoiceTile(
          label: t.localeSystem,
          sublabel: t.localeSystemSubtitle,
          icon: AppIcons.translate,
          selected: current == null,
          onTap: () => settings.setLocale(null),
        ),
        // The names are written in their OWN language on purpose: a
        // reader who cannot read the current interface language still
        // recognises "العربية".
        ChoiceTile(
          label: 'English',
          icon: AppIcons.language,
          selected: current?.languageCode == 'en',
          onTap: () => settings.setLocale(const Locale('en')),
        ),
        ChoiceTile(
          label: 'العربية',
          icon: AppIcons.language,
          selected: current?.languageCode == 'ar',
          onTap: () => settings.setLocale(const Locale('ar')),
        ),
      ],
    );
  }
}
