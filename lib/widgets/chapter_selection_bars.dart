// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The chapter actions of a selection — Novel Details and Updates select
// the same thing (chapters) and act on it the same way. Built on the
// app-wide selection bars (`app_selection_bar.dart`), which every
// selecting list shares; the top bar is `AppSelectionTopBar` directly.

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import 'app_selection_bar.dart';

/// A row's place in a selection, as a glyph: filled check when selected,
/// an empty circle when not. The row's tint alone was about 1.03:1 against
/// an unselected row in light mode — selection shown by colour only.
/// Screen readers get the state from the row itself (`ListTile.selected`).
class SelectionMark extends StatelessWidget {
  const SelectionMark({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Icon(
        selected ? Icons.check_circle : Icons.radio_button_unchecked,
        size: 22,
        color: selected ? scheme.primary : scheme.onSurfaceVariant,
      ),
    );
  }
}

/// Selection-mode actions for chapters: read, unread, bookmark toggle,
/// optionally "mark previous as read", and download — or remove, once
/// every selected chapter is downloaded.
class ChapterSelectionActionBar extends StatelessWidget {
  const ChapterSelectionActionBar({
    super.key,
    required this.allBookmarked,
    required this.allDownloaded,
    required this.onMarkRead,
    required this.onMarkUnread,
    required this.onBookmark,
    required this.onDownload,
    required this.onRemoveDownloads,
    this.showMarkPrevious = false,
    this.onMarkPrevious,
  });

  /// Every selected chapter is bookmarked: the toggle removes bookmarks.
  final bool allBookmarked;

  /// Every selected chapter is downloaded: Download becomes Remove.
  final bool allDownloaded;

  final VoidCallback onMarkRead;
  final VoidCallback onMarkUnread;

  /// Called with the new bookmark state.
  final ValueChanged<bool> onBookmark;

  final VoidCallback onDownload;
  final VoidCallback onRemoveDownloads;

  /// Novel Details only: one chapter as a pivot. Shown disabled while
  /// [onMarkPrevious] is null.
  final bool showMarkPrevious;
  final VoidCallback? onMarkPrevious;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    // Most used first. On Novel Details the fifth (mark previous) puts
    // Mark unread and it under More; Updates fits all four.
    return AppSelectionBar(
      actions: [
        AppSelectionAction(
          icon: Icons.check_circle_outline,
          label: t.chapterActionMarkRead,
          onPressed: onMarkRead,
        ),
        if (allDownloaded)
          AppSelectionAction(
            icon: Icons.delete_outline,
            label: t.chapterDownloadRemove,
            onPressed: onRemoveDownloads,
            destructive: true,
          )
        else
          AppSelectionAction(
            icon: Icons.download_outlined,
            label: t.chapterActionDownload,
            onPressed: onDownload,
          ),
        AppSelectionAction(
          icon: allBookmarked
              ? Icons.bookmark_remove_outlined
              : Icons.bookmark_add_outlined,
          label: allBookmarked
              ? t.chapterActionUnbookmark
              : t.chapterActionBookmark,
          onPressed: () => onBookmark(!allBookmarked),
        ),
        AppSelectionAction(
          icon: Icons.visibility_off_outlined,
          label: t.chapterActionMarkUnread,
          onPressed: onMarkUnread,
        ),
        if (showMarkPrevious)
          AppSelectionAction(
            icon: Icons.checklist_outlined,
            label: t.chapterActionMarkPreviousRead,
            onPressed: onMarkPrevious,
          ),
      ],
    );
  }
}
