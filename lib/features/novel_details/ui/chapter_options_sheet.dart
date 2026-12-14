// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapter Filter / Sort / Display sheet — Novel Details.
//
// Modelled on LNReader's three-tab chapter settings sheet (Filter /
// Sort / Display) but rendered our way: the shared `showResponsiveSheet`
// (bottom sheet on phones, side panel on tablet/desktop) + a Material
// TabBar + our theme. State is a single immutable [ChapterPrefs] owned
// by the screen; the sheet edits a working copy and pushes every change
// back through `onChanged` so the chapter list re-filters / re-sorts
// live behind the sheet.

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/responsive_sheet.dart';

/// Tri-state filter (Tachiyomi / LNReader convention):
///   - off     → no filtering on this axis
///   - include → keep only chapters that match
///   - exclude → keep only chapters that DON'T match
enum ChapterFilterTri { off, include, exclude }

extension ChapterFilterTriX on ChapterFilterTri {
  ChapterFilterTri get next => switch (this) {
    ChapterFilterTri.off => ChapterFilterTri.include,
    ChapterFilterTri.include => ChapterFilterTri.exclude,
    ChapterFilterTri.exclude => ChapterFilterTri.off,
  };
}

enum ChapterSortKey { source, number }

enum ChapterDisplayMode { sourceTitle, chapterNumber }

/// Immutable bag of the user's per-screen chapter preferences.
class ChapterPrefs {
  const ChapterPrefs({
    this.unread = ChapterFilterTri.off,
    this.downloaded = ChapterFilterTri.off,
    this.bookmarked = ChapterFilterTri.off,
    this.sortKey = ChapterSortKey.source,
    this.sortAscending = true,
    this.display = ChapterDisplayMode.sourceTitle,
  });

  final ChapterFilterTri unread;
  final ChapterFilterTri downloaded;
  final ChapterFilterTri bookmarked;
  final ChapterSortKey sortKey;
  final bool sortAscending;
  final ChapterDisplayMode display;

  /// True when any filter axis is active — drives the highlighted
  /// "filters on" state of the header button.
  bool get hasActiveFilter =>
      unread != ChapterFilterTri.off ||
      downloaded != ChapterFilterTri.off ||
      bookmarked != ChapterFilterTri.off;

  ChapterPrefs copyWith({
    ChapterFilterTri? unread,
    ChapterFilterTri? downloaded,
    ChapterFilterTri? bookmarked,
    ChapterSortKey? sortKey,
    bool? sortAscending,
    ChapterDisplayMode? display,
  }) {
    return ChapterPrefs(
      unread: unread ?? this.unread,
      downloaded: downloaded ?? this.downloaded,
      bookmarked: bookmarked ?? this.bookmarked,
      sortKey: sortKey ?? this.sortKey,
      sortAscending: sortAscending ?? this.sortAscending,
      display: display ?? this.display,
    );
  }

  /// Compact JSON for persistence in `novels.chapterPrefs` (enum indices).
  String encode() => jsonEncode({
    'u': unread.index,
    'd': downloaded.index,
    'b': bookmarked.index,
    'sk': sortKey.index,
    'sa': sortAscending,
    'dm': display.index,
  });

  /// Inverse of [encode]. Returns null on null / blank / corrupt input so
  /// the caller falls back to defaults.
  static ChapterPrefs? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      int idx(Object? v, int max) {
        final i = v is int ? v : 0;
        if (i < 0) return 0;
        return i > max ? max : i;
      }

      return ChapterPrefs(
        unread: ChapterFilterTri.values[idx(m['u'], 2)],
        downloaded: ChapterFilterTri.values[idx(m['d'], 2)],
        bookmarked: ChapterFilterTri.values[idx(m['b'], 2)],
        sortKey: ChapterSortKey.values[idx(m['sk'], 1)],
        // Tolerant: a non-bool `sa` (e.g. 1/0 or "true" from a hand-edited
        // row or an encoder change) must NOT throw — a throw here would drop
        // the WHOLE record to defaults via the outer catch.
        sortAscending: switch (m['sa']) {
          final bool b => b,
          final num n => n != 0,
          final String s => s == 'true' || s == '1',
          _ => true,
        },
        display: ChapterDisplayMode.values[idx(m['dm'], 1)],
      );
    } catch (_) {
      return null;
    }
  }
}

Future<void> showChapterOptionsSheet(
  BuildContext context, {
  required ChapterPrefs prefs,
  required ValueChanged<ChapterPrefs> onChanged,
}) {
  final t = AppLocalizations.of(context);
  return showResponsiveSheet<void>(
    context,
    title: t.chapterOptionsTitle,
    body: (_, _) => _ChapterOptionsSheet(initial: prefs, onChanged: onChanged),
  );
}

class _ChapterOptionsSheet extends StatefulWidget {
  const _ChapterOptionsSheet({required this.initial, required this.onChanged});

  final ChapterPrefs initial;
  final ValueChanged<ChapterPrefs> onChanged;

  @override
  State<_ChapterOptionsSheet> createState() => _ChapterOptionsSheetState();
}

class _ChapterOptionsSheetState extends State<_ChapterOptionsSheet> {
  late ChapterPrefs _prefs = widget.initial;

  void _update(ChapterPrefs next) {
    setState(() => _prefs = next);
    widget.onChanged(next); // live-apply behind the sheet
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: t.chapterOptionsFilter),
              Tab(text: t.chapterOptionsSort),
              Tab(text: t.chapterOptionsDisplay),
            ],
          ),
          // The rest of the sheet, not a fixed 196: at 2x text the taller
          // tab bar pushed a fixed-height view past the sheet (a 16 px
          // overflow on a small phone). Each tab's list scrolls within.
          Expanded(
            child: TabBarView(
              children: [_filterTab(t), _sortTab(t), _displayTab(t)],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Filter ────────────────────────────────────────────────────────
  Widget _filterTab(AppLocalizations t) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      children: [
        _TriRow(
          label: t.chapterFilterUnread,
          state: _prefs.unread,
          onTap: () => _update(_prefs.copyWith(unread: _prefs.unread.next)),
        ),
        _TriRow(
          label: t.chapterFilterDownloaded,
          state: _prefs.downloaded,
          onTap: () =>
              _update(_prefs.copyWith(downloaded: _prefs.downloaded.next)),
        ),
        _TriRow(
          label: t.chapterFilterBookmarked,
          state: _prefs.bookmarked,
          onTap: () =>
              _update(_prefs.copyWith(bookmarked: _prefs.bookmarked.next)),
        ),
      ],
    );
  }

  // ─── Sort ──────────────────────────────────────────────────────────
  Widget _sortTab(AppLocalizations t) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      children: [
        _SortRow(
          label: t.chapterSortBySource,
          active: _prefs.sortKey == ChapterSortKey.source,
          ascending: _prefs.sortAscending,
          onTap: () => _onSortTap(ChapterSortKey.source),
        ),
        _SortRow(
          label: t.chapterSortByNumber,
          active: _prefs.sortKey == ChapterSortKey.number,
          ascending: _prefs.sortAscending,
          onTap: () => _onSortTap(ChapterSortKey.number),
        ),
      ],
    );
  }

  void _onSortTap(ChapterSortKey key) {
    if (_prefs.sortKey == key) {
      // Re-tapping the active key flips direction.
      _update(_prefs.copyWith(sortAscending: !_prefs.sortAscending));
    } else {
      // Switching key starts ascending.
      _update(_prefs.copyWith(sortKey: key, sortAscending: true));
    }
  }

  // ─── Display ─────────────────────────────────────────────────────────
  Widget _displayTab(AppLocalizations t) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      children: [
        _RadioRow(
          label: t.chapterDisplaySourceTitle,
          selected: _prefs.display == ChapterDisplayMode.sourceTitle,
          onTap: () =>
              _update(_prefs.copyWith(display: ChapterDisplayMode.sourceTitle)),
        ),
        _RadioRow(
          label: t.chapterDisplayChapterNumber,
          selected: _prefs.display == ChapterDisplayMode.chapterNumber,
          onTap: () => _update(
            _prefs.copyWith(display: ChapterDisplayMode.chapterNumber),
          ),
        ),
      ],
    );
  }
}

/// Tri-state filter row: a leading icon that reflects off / include
/// (check) / exclude (block) + the label.
class _TriRow extends StatelessWidget {
  const _TriRow({
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;
  final ChapterFilterTri state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (state) {
      ChapterFilterTri.off => (
        Icons.check_box_outline_blank,
        scheme.onSurfaceVariant,
      ),
      ChapterFilterTri.include => (Icons.check_box, scheme.primary),
      ChapterFilterTri.exclude => (Icons.disabled_by_default, scheme.primary),
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: AppSpacing.lg),
            Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// Sort row: arrow indicator (up/down) only when this key is active.
class _SortRow extends StatelessWidget {
  const _SortRow({
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
  });

  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: active
                  ? Icon(
                      ascending ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 20,
                      color: scheme.primary,
                    )
                  : null,
            ),
            const SizedBox(width: AppSpacing.lg),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: active ? scheme.primary : null,
                fontWeight: active ? FontWeight.w600 : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mutually-exclusive display option row (radio-like check).
class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 12,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              child: selected
                  ? Icon(Icons.check, size: 20, color: scheme.primary)
                  : null,
            ),
            const SizedBox(width: AppSpacing.lg),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: selected ? scheme.primary : null,
                fontWeight: selected ? FontWeight.w600 : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
