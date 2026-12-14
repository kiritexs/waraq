// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Sources — the step that decides whether the app can do anything.
//
// Waraq ships with no sources, by design: extensions are community JS
// pulled from repositories nobody here controls. That makes a fresh
// install genuinely empty, and a user who finishes setup without
// understanding this lands in a library with nothing in it and no
// obvious reason why. So the step explains the model in one sentence
// and offers the action.
//
// It never blocks. Adding a repository needs a URL the user may not
// have yet, and holding someone at a wall until they go and find one
// would be worse than letting them in to an empty library they now
// understand.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../plugin_repos/data/plugin_repo_providers.dart';
import '../../../plugin_repos/data/repo_names.dart';
import '../../../plugin_repos/ui/plugin_repos_section.dart';
import 'onboarding_step.dart';

class SourcesStep extends OnboardingStep {
  const SourcesStep();

  @override
  String title(AppLocalizations t) => t.onboardingSourcesTitle;

  @override
  String body(AppLocalizations t) => t.onboardingSourcesBody;

  @override
  Widget build(BuildContext context) => const _SourcesBody();
}

class _SourcesBody extends ConsumerWidget {
  const _SourcesBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final repos = ref.watch(pluginReposStreamProvider).valueOrNull ?? const [];

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        FilledButton.icon(
          onPressed: () => showAddRepoSheet(context, ref),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: const Icon(Icons.add_link, size: 18),
          label: Text(t.onboardingSourcesAddRepo),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Confirmation that the URL actually took. Adding a repository
        // is the one action in setup with a failure the user cannot see
        // — a typo'd URL saves fine and simply lists nothing — so the
        // rows appearing here are the receipt.
        if (repos.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: scheme.primary, width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final repo in repos)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            repo.displayNameIn(
                                  Localizations.localeOf(context).languageCode,
                                ) ??
                                repo.url,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: scheme.onPrimaryContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

        const SizedBox(height: AppSpacing.lg),
        Text(
          t.onboardingSourcesLater,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}
