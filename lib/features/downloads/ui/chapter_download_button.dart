// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A chapter's download state as one tappable icon — the same control on
// every chapter list (Novel Details, Updates).
//
// What it shows, and what a tap does, follows the status:
//   none        download glyph       -> download
//   paused      paused glyph         -> download again
//   queued      hourglass (primary)  -> cancel
//   downloading spinner              -> cancel
//   done        check (primary)      -> remove (the caller confirms)
//   failed      error (error colour) -> retry
//   cancelled   refresh              -> retry
//
// The icon is 20 dp, as it always was; the TAP TARGET is the 48 dp floor.
// It used to be 32 dp, which is a miss-tap on a row whose own tap opens
// the reader.

import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/download_service.dart';

class ChapterDownloadButton extends StatelessWidget {
  const ChapterDownloadButton({
    super.key,
    required this.status,
    required this.onDownload,
    required this.onCancel,
    required this.onRetry,
    required this.onRemove,
  });

  /// Null when the chapter has no download row.
  final DownloadStatus? status;
  final VoidCallback? onDownload;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

  static const double _iconSize = 20;
  static const BoxConstraints _target = BoxConstraints(
    minWidth: kMinInteractiveDimension,
    minHeight: kMinInteractiveDimension,
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (
      Widget icon,
      Color? color,
      String tooltip,
      VoidCallback? onTap,
    ) = switch (status) {
      null => (
        const Icon(Icons.download_outlined),
        scheme.onSurfaceVariant,
        t.chapterActionDownload,
        onDownload,
      ),
      // Tapping a paused row re-downloads it, which is what the
      // download affordance means everywhere else.
      DownloadStatus.paused => (
        const Icon(Icons.pause_circle_outline),
        scheme.onSurfaceVariant,
        t.chapterDownloadPaused,
        onDownload,
      ),
      DownloadStatus.queued => (
        const Icon(Icons.hourglass_top_outlined),
        scheme.primary,
        t.chapterDownloadQueued,
        onCancel,
      ),
      DownloadStatus.downloading => (
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        null,
        t.chapterDownloadDownloading,
        onCancel,
      ),
      DownloadStatus.done => (
        const Icon(Icons.download_done),
        scheme.primary,
        t.chapterDownloadRemove,
        onRemove,
      ),
      DownloadStatus.failed => (
        const Icon(Icons.error_outline),
        scheme.error,
        t.chapterDownloadRetry,
        onRetry,
      ),
      DownloadStatus.cancelled => (
        const Icon(Icons.refresh),
        scheme.onSurfaceVariant,
        t.chapterDownloadRetry,
        onRetry,
      ),
    };
    return IconButton(
      icon: icon,
      iconSize: _iconSize,
      padding: EdgeInsets.zero,
      constraints: _target,
      color: color,
      tooltip: tooltip,
      onPressed: onTap,
    );
  }
}
