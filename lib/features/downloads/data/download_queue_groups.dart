// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The download queue, grouped the way a reader thinks about it: by novel.
//
// The table holds one row per chapter, and the queue screen used to show
// them by STATUS first (Downloading / Queued / Paused / …), so one novel's
// forty chapters were split across sections and nothing could say "12 of
// 40". UI/UX batch 2, decision 6: one row per novel with work left, its
// progress counted in whole chapters, then the dead ends as before.
//
// "This batch" — the denominator — is every chapter of the novel still
// waiting or running, plus the ones that FINISHED since the batch began.
// The batch begins when its oldest pending chapter was queued, and reaches
// back through every chapter that finished after that point (it was part
// of the same run of work, so its own queue time can extend the start).
// Counted by finish time, not queue time: chapters queued one tap at a
// time each get their own timestamp, and the worker takes them oldest
// first, so every finished one was queued BEFORE every pending one — a
// queue-time rule counted none of them and the ring sat at zero.
// Finished chapters from an earlier, separate download of the same novel
// (still listed until "Clear completed") don't count: they finished
// before this run of work began.

import '../../../core/database/database.dart';
import 'download_service.dart';

/// Where a novel's remaining chapters stand.
enum NovelQueueState {
  /// At least one chapter is being fetched now.
  downloading,

  /// Queued behind other work; nothing of it is running yet.
  waiting,

  /// Every remaining chapter is paused.
  paused,
}

/// One novel with chapters left to download.
class NovelQueueGroup {
  const NovelQueueGroup({
    required this.novel,
    required this.pending,
    required this.done,
    required this.state,
    required this.batchStart,
  });

  final NovelEntity novel;

  /// Its chapters still downloading, queued or paused, oldest first.
  final List<DownloadQueueRow> pending;

  /// Chapters of this batch already downloaded.
  final int done;

  final NovelQueueState state;

  /// When the oldest pending chapter was queued — the batch's start.
  final DateTime batchStart;

  int get total => done + pending.length;

  /// Share of the batch downloaded, 0–1.
  double get fraction => total == 0 ? 0 : done / total;
}

/// The queue for display: novels with work left, then the rest by status.
class DownloadQueueView {
  const DownloadQueueView({
    required this.active,
    required this.failed,
    required this.cancelled,
    required this.finished,
  });

  /// Downloading first, then waiting, then paused; each in queue order.
  final List<NovelQueueGroup> active;
  final List<DownloadQueueRow> failed;
  final List<DownloadQueueRow> cancelled;
  final List<DownloadQueueRow> finished;

  bool get isEmpty =>
      active.isEmpty && failed.isEmpty && cancelled.isEmpty && finished.isEmpty;
}

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0);

DownloadQueueView groupDownloadQueue(List<DownloadQueueRow> rows) {
  final pendingByNovel = <int, List<DownloadQueueRow>>{};
  final doneByNovel = <int, List<DownloadQueueRow>>{};
  final failed = <DownloadQueueRow>[];
  final cancelled = <DownloadQueueRow>[];
  final finished = <DownloadQueueRow>[];

  for (final row in rows) {
    switch (DownloadStatus.fromKey(row.download.status)) {
      case DownloadStatus.downloading:
      case DownloadStatus.queued:
      case DownloadStatus.paused:
        pendingByNovel.putIfAbsent(row.novel.id, () => []).add(row);
      case DownloadStatus.done:
        finished.add(row);
        doneByNovel.putIfAbsent(row.novel.id, () => []).add(row);
      case DownloadStatus.failed:
        failed.add(row);
      case DownloadStatus.cancelled:
        cancelled.add(row);
    }
  }

  final active = <NovelQueueGroup>[];
  for (final entry in pendingByNovel.entries) {
    final pending = [...entry.value]
      ..sort(
        (a, b) => (a.download.queuedAt ?? _epoch).compareTo(
          b.download.queuedAt ?? _epoch,
        ),
      );
    final doneRows = doneByNovel[entry.key] ?? const <DownloadQueueRow>[];
    var batchStart = pending.first.download.queuedAt ?? _epoch;
    // Reach back through finished chapters that belong to this run: one
    // that finished after the batch began started (was queued) with it.
    var inBatch = <DownloadQueueRow>[];
    while (true) {
      inBatch = [
        for (final r in doneRows)
          if (r.download.completedAt != null &&
              !r.download.completedAt!.isBefore(batchStart))
            r,
      ];
      var earliest = batchStart;
      for (final r in inBatch) {
        final q = r.download.queuedAt;
        if (q != null && q.isBefore(earliest)) earliest = q;
      }
      if (earliest == batchStart) break;
      batchStart = earliest;
    }
    final done = inBatch.length;
    final statuses = {
      for (final r in pending) DownloadStatus.fromKey(r.download.status),
    };
    final state = statuses.contains(DownloadStatus.downloading)
        ? NovelQueueState.downloading
        : statuses.contains(DownloadStatus.queued)
        ? NovelQueueState.waiting
        : NovelQueueState.paused;
    active.add(
      NovelQueueGroup(
        novel: pending.first.novel,
        pending: pending,
        done: done,
        state: state,
        batchStart: batchStart,
      ),
    );
  }
  active.sort((a, b) {
    final byState = a.state.index.compareTo(b.state.index);
    if (byState != 0) return byState;
    return a.batchStart.compareTo(b.batchStart);
  });

  return DownloadQueueView(
    active: active,
    failed: failed,
    cancelled: cancelled,
    finished: finished,
  );
}
