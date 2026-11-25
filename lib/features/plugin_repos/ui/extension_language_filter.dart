// Which languages the Extensions tab shows.
//
// A repo can advertise several hundred extensions across thirty
// languages, and a reader wants two of them. Without a filter the list
// is a wall you scroll past rather than read — the same reason Mihon
// puts a language filter on its extension list.
//
// Lives with the extension lists rather than under `browse/`: both the
// installed list (Browse) and the catalogue (plugin_repos) filter
// through it, and putting it in Browse made `plugin_repos` import
// `browse` while `browse` already imported `plugin_repos` — a cycle
// Dart tolerates and a reader should not have to.
//
// EMPTY MEANS EVERYTHING. The stored set starts empty and that renders
// the full list: a filter that hides things before the user has asked
// it to is indistinguishable from missing data, and it is the first
// thing they would report as a bug.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/language_label.dart';

/// The languages the user has chosen to see. Empty = no filter.
final extensionLanguageFilterProvider = StreamProvider<Set<String>>((ref) {
  final db = ref.watch(databaseProvider);
  return AppSettingsService(db).watchExtensionLanguageFilter();
});

/// Applies the stored filter to any list carrying a language tag.
///
/// Generic over the row type so the installed list (`PluginEntity`) and
/// the available list (`AvailablePlugin`) cannot diverge — filtering one
/// and not the other is the failure this shape rules out.
List<T> applyLanguageFilter<T>(
  List<T> items,
  Set<String> languages,
  String Function(T) languageOf,
) {
  if (languages.isEmpty) return items;
  final wanted = languages.map((l) => l.toLowerCase()).toSet();
  return items
      .where((i) => wanted.contains(languageOf(i).toLowerCase()))
      .toList();
}

/// Filter icon for the Extensions tab — carries a dot while a filter is
/// active, because a list silently hiding rows with nothing on screen to
/// say so is how a user concludes their extensions vanished.
class ExtensionLanguageFilterButton extends ConsumerWidget {
  const ExtensionLanguageFilterButton({super.key, required this.available});

  /// Every language present across the installed + available lists.
  final Set<String> available;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final selected =
        ref.watch(extensionLanguageFilterProvider).valueOrNull ?? const {};
    final active = selected.isNotEmpty;

    return IconButton(
      tooltip: t.browseFilterLanguages,
      isSelected: active,
      onPressed: () => showExtensionLanguageFilter(context, ref, available),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            Icons.filter_list_rounded,
            color: active ? scheme.primary : scheme.onSurfaceVariant,
          ),
          if (active)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showExtensionLanguageFilter(
  BuildContext context,
  WidgetRef ref,
  Set<String> available,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _LanguageFilterSheet(available: available),
  );
}

class _LanguageFilterSheet extends ConsumerWidget {
  const _LanguageFilterSheet({required this.available});

  final Set<String> available;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final selected =
        ref.watch(extensionLanguageFilterProvider).valueOrNull ?? const {};
    final settings = AppSettingsService(ref.watch(databaseProvider));

    // Sorted by the label the user reads, not the tag underneath it —
    // "العربية" filed under 'a' is only sensible to whoever wrote it.
    final langs = available.toList()
      ..sort((a, b) => languageLabel(a).compareTo(languageLabel(b)));

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t.browseFilterLanguages,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (selected.isNotEmpty)
                  TextButton(
                    onPressed: () => settings.setExtensionLanguageFilter({}),
                    child: Text(t.browseFilterLanguagesAll),
                  ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final lang in langs)
                  CheckboxListTile(
                    value: selected.contains(lang),
                    title: Text(languageLabel(lang)),
                    onChanged: (on) {
                      final next = {...selected};
                      if (on ?? false) {
                        next.add(lang);
                      } else {
                        next.remove(lang);
                      }
                      settings.setExtensionLanguageFilter(next);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }
}
