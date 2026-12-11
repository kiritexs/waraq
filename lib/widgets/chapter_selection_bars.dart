// The selection-mode bars of a chapter list — Novel Details and Updates
// select the same thing (chapters) and act on it the same way, so they
// share one top bar and one action bar.
//
// The top bar is slim: exit, count, and Select all / Invert in the
// overflow. The actions live in a BottomAppBar, where they fit on a phone
// without crowding the title.

import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';

/// Selection-mode app bar for a chapter list.
class ChapterSelectionAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const ChapterSelectionAppBar({
    super.key,
    required this.count,
    required this.onExit,
    required this.onSelectAll,
    required this.onInvert,
  });

  final int count;
  final VoidCallback onExit;
  final VoidCallback onSelectAll;
  final VoidCallback onInvert;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: t.chapterSelectionExit,
        onPressed: onExit,
      ),
      title: Text(t.chapterSelectionTitle(count)),
      actions: [
        PopupMenuButton<_Overflow>(
          icon: const Icon(Icons.more_vert),
          onSelected: (action) => switch (action) {
            _Overflow.selectAll => onSelectAll(),
            _Overflow.invert => onInvert(),
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: _Overflow.selectAll,
              child: Text(t.chapterSelectionSelectAll),
            ),
            PopupMenuItem(
              value: _Overflow.invert,
              child: Text(t.chapterSelectionInvert),
            ),
          ],
        ),
      ],
    );
  }
}

enum _Overflow { selectAll, invert }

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
    return BottomAppBar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            icon: const Icon(Icons.check_circle_outline),
            tooltip: t.chapterActionMarkRead,
            onPressed: onMarkRead,
          ),
          IconButton(
            icon: const Icon(Icons.visibility_off_outlined),
            tooltip: t.chapterActionMarkUnread,
            onPressed: onMarkUnread,
          ),
          IconButton(
            icon: Icon(
              allBookmarked
                  ? Icons.bookmark_remove_outlined
                  : Icons.bookmark_add_outlined,
            ),
            tooltip: allBookmarked
                ? t.chapterActionUnbookmark
                : t.chapterActionBookmark,
            onPressed: () => onBookmark(!allBookmarked),
          ),
          if (showMarkPrevious)
            IconButton(
              icon: const Icon(Icons.checklist_outlined),
              tooltip: t.chapterActionMarkPreviousRead,
              onPressed: onMarkPrevious,
            ),
          if (allDownloaded)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: t.chapterDownloadRemove,
              onPressed: onRemoveDownloads,
            )
          else
            IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: t.chapterActionDownload,
              onPressed: onDownload,
            ),
        ],
      ),
    );
  }
}
