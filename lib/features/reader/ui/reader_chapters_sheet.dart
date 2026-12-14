// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapter-list sheet — opened from the Reader bottom bar's list icon.
// Modal bottom sheet with every chapter of the current novel, the
// active one highlighted + auto-scrolled-to on open. Tap → navigate
// to that chapter's reader.

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/responsive_sheet.dart';

/// Opens the chapters list — bottom modal on phones, trailing-edge
/// side panel on tablet/desktop. [siblings] is the full sorted
/// chapter list from the ReaderState; [currentChapterId] gets the
/// active-row highlight + auto-scroll target.
Future<void> showChaptersListSheet(
  BuildContext context, {
  required String novelTitle,
  required List<ChapterEntity> siblings,
  required int currentChapterId,
}) async {
  final t = AppLocalizations.of(context);
  await showResponsiveSheet<void>(
    context,
    title: t.readerChaptersTitle,
    body: (_, scrollController) => _ChaptersSheet(
      scrollController: scrollController,
      novelTitle: novelTitle,
      siblings: siblings,
      currentChapterId: currentChapterId,
    ),
  );
}

class _ChaptersSheet extends StatefulWidget {
  const _ChaptersSheet({
    required this.scrollController,
    required this.novelTitle,
    required this.siblings,
    required this.currentChapterId,
  });

  final ScrollController scrollController;
  final String novelTitle;
  final List<ChapterEntity> siblings;
  final int currentChapterId;

  @override
  State<_ChaptersSheet> createState() => _ChaptersSheetState();
}

class _ChaptersSheetState extends State<_ChaptersSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  void _scrollToCurrent() {
    final idx = widget.siblings.indexWhere(
      (c) => c.id == widget.currentChapterId,
    );
    if (idx < 0 || !widget.scrollController.hasClients) return;
    const rowHeight = 56.0;
    // Centre the active row in the visible area.
    final viewport = widget.scrollController.position.viewportDimension;
    final target = (idx * rowHeight) - (viewport / 2) + (rowHeight / 2);
    widget.scrollController.jumpTo(
      target.clamp(0.0, widget.scrollController.position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            // An ICU plural, not "one / many": Arabic has six forms and
            // the noun and number agree differently in each (فصلان, ٣ فصول,
            // ١١ فصلًا) — the two fixed words got most counts wrong.
            child: Text(
              '${widget.novelTitle} · '
              '${t.downloadsChapterCount(widget.siblings.length)}',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: widget.scrollController,
              itemExtent: 56,
              itemCount: widget.siblings.length,
              itemBuilder: (ctx, i) {
                final c = widget.siblings[i];
                final selected = c.id == widget.currentChapterId;
                return _ChapterRow(
                  chapter: c,
                  index: i,
                  selected: selected,
                  onTap: () {
                    Navigator.of(context).pop();
                    if (!selected) {
                      // pushReplacement (not `go`) so the back target
                      // (Novel Details) underneath the reader survives
                      // chapter-to-chapter jumps.
                      ctx.pushReplacement('/reader/${c.id}');
                    }
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.chapter,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final ChapterEntity chapter;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer.withValues(alpha: 0.4)
              : null,
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            // Grows with the text: a fixed 32 broke "10" into "1" over
            // "0" at 2x.
            SizedBox(
              width: MediaQuery.textScalerOf(context).scale(32),
              child: Text(
                '${index + 1}',
                maxLines: 1,
                softWrap: false,
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Expanded(
              child: Text(
                chapter.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium?.copyWith(
                  color: selected ? scheme.primary : null,
                  fontWeight: selected ? FontWeight.w600 : null,
                ),
              ),
            ),
            if (chapter.isRead)
              Icon(Icons.check, size: 16, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
