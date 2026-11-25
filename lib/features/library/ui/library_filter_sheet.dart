// Library filter sheet — opened from the AppBar filter icon.
//
// Filters: read status (all / has-unread / all-read), language
// (multi-select pulled from the novels currently in the library),
// source plugin (multi-select pulled from installed plugins).
//
// Bottom-sheet on mobile, side-panel on tablet/desktop via the
// shared `showResponsiveSheet`. State is owned by the sheet itself
// and committed back through callbacks per change so the Library
// behind updates live as filters toggle.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/settings/app_settings_service.dart';
import '../data/library_plugin_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/responsive_sheet.dart';
import '../data/library_providers.dart';

Future<void> showLibraryFilterSheet(BuildContext context) async {
  final t = AppLocalizations.of(context);
  await showResponsiveSheet<void>(
    context,
    title: t.libraryFilterTitle,
    body: (_, scrollController) =>
        _LibraryFilterSheet(scrollController: scrollController),
  );
}

class _LibraryFilterSheet extends ConsumerWidget {
  const _LibraryFilterSheet({required this.scrollController});

  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final svc = ref.read(appSettingsServiceProvider);
    final read =
        ref.watch(libraryReadFilterProvider).valueOrNull ??
        LibraryReadFilter.all;
    final selectedLangs =
        ref.watch(libraryLanguageFilterProvider).valueOrNull ??
        const <String>{};
    final selectedPlugins =
        ref.watch(libraryPluginFilterProvider).valueOrNull ?? const <String>{};
    final selectedStatuses =
        ref.watch(libraryStatusFilterProvider).valueOrNull ?? const <String>{};
    final downloadedFilter =
        ref.watch(libraryDownloadedFilterProvider).valueOrNull ??
        TriState.ignored;
    final startedFilter =
        ref.watch(libraryStartedFilterProvider).valueOrNull ?? TriState.ignored;
    final bookmarkedFilter =
        ref.watch(libraryBookmarkedFilterProvider).valueOrNull ??
        TriState.ignored;
    final novels = ref.watch(libraryNovelsProvider).valueOrNull ?? const [];
    final plugins =
        ref.watch(installedPluginsProvider).valueOrNull ??
        const <PluginEntity>[];

    // Derive available languages from the current library — only
    // show filter chips for languages the user actually has, so the
    // sheet doesn't list every plugin language.
    final availableLangs = <String>{
      for (final n in novels)
        if (n.language != null && n.language!.isNotEmpty) n.language!,
    }..addAll(selectedLangs); // keep selected ones visible even if 0 novels

    // Novel-status filter options — only statuses actually present in the
    // library (lowercased to match the badge's normalisation).
    final availableStatuses = <String>{
      for (final n in novels)
        if (n.status != null && n.status!.isNotEmpty) n.status!.toLowerCase(),
    }..addAll(selectedStatuses);

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      children: [
        AppSectionHeader(t.libraryFilterReadStatus),
        AppPanel(
          children: [
            for (final option in LibraryReadFilter.values)
              AppListRow(
                title: switch (option) {
                  LibraryReadFilter.all => t.libraryFilterReadAll,
                  LibraryReadFilter.hasUnread => t.libraryFilterReadHasUnread,
                  LibraryReadFilter.allRead => t.libraryFilterReadAllRead,
                },
                onTap: () => svc.setLibraryReadFilter(option),
                trailing: option == read
                    ? Icon(
                        Icons.check,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : const SizedBox(width: 18),
              ),
          ],
        ),
        AppSectionHeader(t.libraryFilterTitle),
        _TriStateRow(
          label: t.libraryFilterDownloaded,
          value: downloadedFilter,
          onChanged: svc.setLibraryDownloadedFilter,
        ),
        _TriStateRow(
          label: t.libraryFilterStarted,
          value: startedFilter,
          onChanged: svc.setLibraryStartedFilter,
        ),
        _TriStateRow(
          label: t.libraryFilterBookmarked,
          value: bookmarkedFilter,
          onChanged: svc.setLibraryBookmarkedFilter,
        ),
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xs,
            top: AppSpacing.xs,
          ),
          child: Text(
            t.libraryFilterTriHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (availableStatuses.isNotEmpty) ...[
          AppSectionHeader(t.libraryFilterStatus),
          _ChipWrap(
            options: availableStatuses.toList()..sort(),
            selected: selectedStatuses,
            labelOf: (raw) => _statusLabel(context, raw),
            onChanged: svc.setLibraryStatusFilter,
          ),
        ],
        if (availableLangs.isNotEmpty) ...[
          AppSectionHeader(t.libraryFilterLanguage),
          _ChipWrap(
            options: availableLangs.toList()..sort(),
            selected: selectedLangs,
            labelOf: (raw) => _languageLabel(raw),
            onChanged: svc.setLibraryLanguageFilter,
          ),
        ],
        if (plugins.isNotEmpty) ...[
          AppSectionHeader(t.libraryFilterSource),
          _ChipWrap(
            options: plugins.map((p) => p.id).toList(),
            selected: selectedPlugins,
            labelOf: (pid) => plugins.firstWhere((p) => p.id == pid).name,
            onChanged: svc.setLibraryPluginFilter,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: () async {
            await svc.setLibraryReadFilter(LibraryReadFilter.all);
            await svc.setLibraryStatusFilter(const {});
            await svc.setLibraryLanguageFilter(const {});
            await svc.setLibraryPluginFilter(const {});
            await svc.setLibraryDownloadedFilter(TriState.ignored);
            await svc.setLibraryStartedFilter(TriState.ignored);
            await svc.setLibraryBookmarkedFilter(TriState.ignored);
          },
          icon: const Icon(Icons.refresh),
          label: Text(t.libraryFilterReset),
        ),
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

/// Multi-select chip cloud — each option is a `FilterChip`. Tap
/// toggles its membership in [selected]; the new set is passed to
/// [onChanged] for persistence.
class _ChipWrap extends StatelessWidget {
  const _ChipWrap({
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<String> options;
  final Set<String> selected;
  final String Function(String) labelOf;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.sm,
        horizontal: 4,
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final o in options)
            FilterChip(
              label: Text(labelOf(o)),
              selected: selected.contains(o),
              onSelected: (on) {
                final next = Set<String>.from(selected);
                if (on) {
                  next.add(o);
                } else {
                  next.remove(o);
                }
                onChanged(next);
              },
            ),
        ],
      ),
    );
  }
}

/// BCP-47 tag → user-facing label. Mirrors the convention used by
/// `_LanguageHeader` in browse_screen.dart.
String _languageLabel(String tag) {
  return switch (tag.toLowerCase()) {
    'en' => 'English',
    'ar' => 'العربية',
    'fa' => 'فارسی',
    'he' => 'עברית',
    'ur' => 'اردو',
    'es' => 'Español',
    'fr' => 'Français',
    'de' => 'Deutsch',
    'it' => 'Italiano',
    'pt' => 'Português',
    'ru' => 'Русский',
    'zh' => '中文',
    'ja' => '日本語',
    'ko' => '한국어',
    'tr' => 'Türkçe',
    'id' => 'Bahasa Indonesia',
    'vi' => 'Tiếng Việt',
    'th' => 'ไทย',
    _ => tag.toUpperCase(),
  };
}

/// Lowercased novel-status string → user-facing label, reusing the
/// novel-status l10n keys so the chip text matches the badge on the
/// novel screen.
String _statusLabel(BuildContext context, String raw) {
  final t = AppLocalizations.of(context);
  return switch (raw.toLowerCase()) {
    'ongoing' => t.novelStatusOngoing,
    'completed' => t.novelStatusCompleted,
    'hiatus' => t.novelStatusHiatus,
    'licensed' => t.novelStatusLicensed,
    'cancelled' || 'canceled' => t.novelStatusCancelled,
    'publishing finished' ||
    'publishing_finished' ||
    'publishingfinished' => t.novelStatusPublishingFinished,
    _ => t.novelStatusUnknown,
  };
}

/// One tri-state filter as a single tappable row.
///
/// A checkbox can only express two of the three states, so the state is
/// carried by the ICON: blank / check / cross. That keeps the whole
/// filter to one tap target and one line, which is what makes it
/// affordable to offer several of them.
class _TriStateRow extends StatelessWidget {
  const _TriStateRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final TriState value;
  final ValueChanged<TriState> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (value) {
      // Not `outline`: a control needs 3:1 against its background, and
      // the hairline border colour is 1.22:1.
      TriState.ignored => (
        Icons.check_box_outline_blank,
        scheme.onSurfaceVariant,
      ),
      TriState.included => (Icons.check_box_outlined, scheme.primary),
      // Distinct GLYPH, not just a distinct colour — "exclude" has to be
      // legible without relying on colour vision.
      TriState.excluded => (Icons.disabled_by_default_outlined, scheme.error),
    };
    return AppPanel(
      children: [
        AppListRow(
          title: label,
          leading: Icon(icon, size: 22, color: color),
          onTap: () => onChanged(value.next),
        ),
      ],
    );
  }
}
