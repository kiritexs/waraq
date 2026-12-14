// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The queue grouped by novel: one entry per novel with work left, its
// progress counted over THIS batch only.
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/features/downloads/data/download_queue_groups.dart';
import 'package:novel/features/downloads/data/download_service.dart';

final _t0 = DateTime(2026, 12, 12, 10);

NovelEntity _novel(int id) => NovelEntity(
  id: id,
  sourceId: 'src',
  url: '/n$id',
  title: 'Novel $id',
  inLibrary: true,
  unreadCount: 0,
  isManga: false,
);

var _nextId = 1;

DownloadQueueRow _row(
  int novelId,
  DownloadStatus status, {
  required DateTime queuedAt,
  DateTime? completedAt,
}) {
  final id = _nextId++;
  return (
    download: DownloadEntity(
      id: id,
      chapterId: id,
      status: status.name,
      attempts: 0,
      queuedAt: queuedAt,
      // A finished chapter finished a minute after it was queued, unless
      // the test says when.
      completedAt:
          completedAt ??
          (status == DownloadStatus.done
              ? queuedAt.add(const Duration(minutes: 1))
              : null),
    ),
    chapter: ChapterEntity(
      id: id,
      novelId: novelId,
      url: '/c$id',
      name: 'Chapter $id',
      isRead: false,
      isBookmarked: false,
      scrollPosition: 0,
    ),
    novel: _novel(novelId),
  );
}

void main() {
  test('one entry per novel, counting done over the batch', () {
    final rows = [
      for (var i = 0; i < 12; i++) _row(1, DownloadStatus.done, queuedAt: _t0),
      _row(1, DownloadStatus.downloading, queuedAt: _t0),
      for (var i = 0; i < 27; i++)
        _row(1, DownloadStatus.queued, queuedAt: _t0),
    ];
    final view = groupDownloadQueue(rows);
    expect(view.active, hasLength(1));
    final g = view.active.single;
    expect(g.done, 12);
    expect(g.total, 40);
    expect(g.state, NovelQueueState.downloading);
    expect(g.fraction, closeTo(0.3, 1e-9));
    // Finished chapters still list under Finished.
    expect(view.finished, hasLength(12));
  });

  test('an earlier, separate download of the novel does not count', () {
    final yesterday = _t0.subtract(const Duration(days: 1));
    final rows = [
      for (var i = 0; i < 100; i++)
        _row(1, DownloadStatus.done, queuedAt: yesterday),
      _row(1, DownloadStatus.done, queuedAt: _t0),
      _row(1, DownloadStatus.queued, queuedAt: _t0),
    ];
    final g = groupDownloadQueue(rows).active.single;
    expect(g.done, 1, reason: 'yesterday\'s 100 were another batch');
    expect(g.total, 2);
  });

  test('chapters added to a running batch join it', () {
    final later = _t0.add(const Duration(minutes: 5));
    final rows = [
      _row(1, DownloadStatus.done, queuedAt: _t0),
      _row(1, DownloadStatus.downloading, queuedAt: _t0),
      _row(1, DownloadStatus.queued, queuedAt: later),
    ];
    final g = groupDownloadQueue(rows).active.single;
    expect(g.total, 3);
    expect(g.done, 1);
  });

  test('state: waiting when nothing runs, paused when all are paused', () {
    final rows = [
      _row(1, DownloadStatus.downloading, queuedAt: _t0),
      _row(2, DownloadStatus.queued, queuedAt: _t0),
      _row(3, DownloadStatus.paused, queuedAt: _t0),
      _row(3, DownloadStatus.paused, queuedAt: _t0),
    ];
    final view = groupDownloadQueue(rows);
    expect(view.active.map((g) => (g.novel.id, g.state)), [
      (1, NovelQueueState.downloading),
      (2, NovelQueueState.waiting),
      (3, NovelQueueState.paused),
    ]);
  });

  test('waiting novels keep queue order', () {
    final rows = [
      _row(
        2,
        DownloadStatus.queued,
        queuedAt: _t0.add(const Duration(hours: 1)),
      ),
      _row(3, DownloadStatus.queued, queuedAt: _t0),
    ];
    expect(groupDownloadQueue(rows).active.map((g) => g.novel.id), [3, 2]);
  });

  test('failed and cancelled stay out of the active entries', () {
    final rows = [
      _row(1, DownloadStatus.failed, queuedAt: _t0),
      _row(1, DownloadStatus.cancelled, queuedAt: _t0),
    ];
    final view = groupDownloadQueue(rows);
    expect(view.active, isEmpty);
    expect(view.failed, hasLength(1));
    expect(view.cancelled, hasLength(1));
    expect(view.isEmpty, isFalse);
  });

  test('chapters queued one at a time still count as they finish', () {
    // Each tap queues one chapter with its own time; the worker takes the
    // oldest first, so every finished chapter was queued before every
    // pending one. Counting by queue time showed "0 of 3", "0 of 2"…
    final t1 = _t0, t2 = _t0.add(const Duration(seconds: 5));
    final t3 = _t0.add(const Duration(seconds: 10));
    final rows = [
      _row(
        1,
        DownloadStatus.done,
        queuedAt: t1,
        completedAt: t3.add(const Duration(seconds: 1)),
      ),
      _row(1, DownloadStatus.downloading, queuedAt: t2),
      _row(1, DownloadStatus.queued, queuedAt: t3),
    ];
    final g = groupDownloadQueue(rows).active.single;
    expect(g.done, 1);
    expect(g.total, 3);
  });

  test('a second batch added mid-way joins the run, no jump back', () {
    final later = _t0.add(const Duration(hours: 1));
    final rows = [
      // First batch: 3 done long ago in the run, the last one finished
      // after the second batch was queued.
      for (var i = 0; i < 3; i++)
        _row(
          1,
          DownloadStatus.done,
          queuedAt: _t0,
          completedAt: _t0.add(Duration(minutes: 10 + i)),
        ),
      _row(
        1,
        DownloadStatus.done,
        queuedAt: _t0,
        completedAt: later.add(const Duration(minutes: 1)),
      ),
      // Second batch, queued later, still pending.
      for (var i = 0; i < 2; i++)
        _row(1, DownloadStatus.queued, queuedAt: later),
    ];
    final g = groupDownloadQueue(rows).active.single;
    expect(g.done, 4, reason: 'the whole run, not just since `later`');
    expect(g.total, 6);
  });
}
