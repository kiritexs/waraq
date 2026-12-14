// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which library categories something applies to — library updates, or
// downloading new chapters — picked as include / exclude per category.
//
// Mihon's dialog, as a sheet: one tri-state row per category (the same
// row the library filter uses), plus "Uncategorized" for novels in no
// category. Each tap is saved at once; there is no OK to forget.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/settings/update_preferences.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_info_note.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/responsive_sheet.dart';
import '../../../widgets/tri_state_row.dart';
import '../data/category_service.dart';

/// Turns the stored scope into the new one. The caller applies it to the
/// STORED value (see `AppSettingsService.updateLibraryUpdateCategories`),
/// not to what the sheet last showed, so quick taps are never lost.
typedef CategoryScopeChange = CategoryScope Function(CategoryScope current);

/// Opens the picker. [scope] is watched, so the rows follow every tap;
/// [update] saves.
Future<void> showCategoryScopeSheet(
  BuildContext context, {
  required String title,
  required ProviderListenable<AsyncValue<CategoryScope>> scope,
  required Future<void> Function(CategoryScopeChange change) update,
}) => showResponsiveSheet<void>(
  context,
  title: title,
  body: (_, scrollController) => _CategoryScopeSheet(
    scrollController: scrollController,
    title: title,
    scope: scope,
    update: update,
  ),
);

/// The subtitle of a categories row: "All categories", or how many are
/// included and excluded. Counts only categories that still exist.
String describeCategoryScope(
  AppLocalizations t,
  CategoryScope scope,
  Iterable<CategoryEntity> categories,
) {
  final live = scope.restrictedTo({for (final c in categories) c.id});
  return live.isUnrestricted
      ? t.categoryScopeAll
      : t.categoryScopeSummary(live.included.length, live.excluded.length);
}

class _CategoryScopeSheet extends ConsumerWidget {
  const _CategoryScopeSheet({
    required this.scrollController,
    required this.title,
    required this.scope,
    required this.update,
  });

  final ScrollController scrollController;
  final String title;
  final ProviderListenable<AsyncValue<CategoryScope>> scope;
  final Future<void> Function(CategoryScopeChange change) update;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final current = ref.watch(scope).valueOrNull ?? const CategoryScope();
    final categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <CategoryEntity>[];

    Widget row(int id, String label) => TriStateRow(
      label: label,
      value: _stateOf(current, id),
      onChanged: (v) => update(
        (stored) => stored.withCategory(
          id,
          include: v == TriState.included,
          exclude: v == TriState.excluded,
        ),
      ),
    );

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        // The phone sheet shows no title of its own (only the tablet side
        // panel does), and the update and download pickers are otherwise
        // identical — so say which one this is.
        AppSectionHeader(title),
        AppInfoNote(t.categoryScopeHint),
        const SizedBox(height: AppSpacing.md),
        row(CategoryScope.uncategorized, t.categoryUncategorized),
        for (final c in categories) row(c.id, c.name),
      ],
    );
  }

  static TriState _stateOf(CategoryScope scope, int id) =>
      scope.excluded.contains(id)
      ? TriState.excluded
      : scope.included.contains(id)
      ? TriState.included
      : TriState.ignored;
}
