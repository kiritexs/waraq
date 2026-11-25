// Library categories management screen — Settings → Categories.
//
// CRUD on the `categories` table. Add via FAB, rename via row tap,
// delete via swipe / overflow, reorder via long-press drag. Library
// AppBar uses the same list to render its TabBar (always with an
// "All" tab prepended).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../data/category_service.dart';
import '../../../widgets/error_state.dart';

class SettingsCategoriesScreen extends ConsumerWidget {
  const SettingsCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final svc = ref.watch(categoryServiceProvider);
    final asyncList = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.categoriesTitle)),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: Text(t.categoriesAdd),
        onPressed: () => _addOrRename(context, svc),
      ),
      body: asyncList.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.categoriesLoadFailed,
          details: e.toString(),
          retryLabel: t.commonRetry,
          onRetry: () => ref.invalidate(categoriesProvider),
        ),
        data: (list) {
          if (list.isEmpty) return _EmptyState(t: t);
          return ReorderableListView.builder(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            itemCount: list.length,
            // `newIndex` already counts as if the dragged item were gone.
            onReorderItem: (oldIndex, newIndex) async {
              final ids = list.map((c) => c.id).toList();
              final moved = ids.removeAt(oldIndex);
              ids.insert(newIndex, moved);
              await svc.reorder(ids);
            },
            itemBuilder: (ctx, i) {
              final c = list[i];
              return _CategoryRow(
                key: ValueKey(c.id),
                category: c,
                onRename: () => _addOrRename(context, svc, existing: c),
                onDelete: () => _confirmDelete(context, svc, c),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _addOrRename(
    BuildContext context,
    CategoryService svc, {
    CategoryEntity? existing,
  }) async {
    final t = AppLocalizations.of(context);
    final controller = TextEditingController(text: existing?.name ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? t.categoriesAdd : t.categoriesRename),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: t.categoriesNameHint),
          onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.pluginSettingsCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(t.pluginSettingsSave),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    if (existing == null) {
      await svc.add(result);
    } else {
      await svc.rename(existing.id, result);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    CategoryService svc,
    CategoryEntity c,
  ) async {
    final t = AppLocalizations.of(context);
    final confirmed = await showAdaptiveDestructiveDialog(
      context: context,
      title: t.categoriesDeleteTitle(c.name),
      message: t.categoriesDeleteBody,
      destructiveLabel: t.categoriesDelete,
    );
    if (confirmed == true) await svc.remove(c.id);
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    super.key,
    required this.category,
    required this.onRename,
    required this.onDelete,
  });

  final CategoryEntity category;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppPanel(
        children: [
          AppListRow(
            title: category.name,
            leadingIcon: Icons.label_outline,
            onTap: onRename,
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: t.categoriesDelete,
              onPressed: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.t});

  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.label_off_outlined,
              size: 56,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              t.categoriesEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.categoriesEmptyBody,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
