// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Records what would have been posted, so notification behaviour can be
// asserted without a platform channel.

import 'package:novel/core/notifications/notification_service.dart';

typedef PostedChapters = ({
  int novelId,
  String title,
  List<String> names,
  int total,
});

class FakeNotificationService implements NotificationService {
  final List<PostedChapters> newChapters = [];
  final List<({int novels, int chapters})> summaries = [];
  final List<({String title, int current, int total})> progress = [];
  final List<int> sweepFailures = [];
  final List<int> cancelled = [];
  bool permitted = true;
  bool initialised = false;

  @override
  Future<void> init({NotificationTap? onTap}) async {
    initialised = true;
    // Kept so a test can "tap" a notification. The real service keeps
    // the FIRST caller's handler; so does this.
    this.onTap ??= onTap;
  }

  /// The tap handler the app wired, if any.
  NotificationTap? onTap;

  @override
  Future<bool> isPermitted() async => permitted;

  @override
  Future<bool> request() async => permitted;

  @override
  Future<void> showNewChapters({
    required int novelId,
    required String novelTitle,
    required List<String> chapterNames,
    required int totalNew,
  }) async {
    newChapters.add((
      novelId: novelId,
      title: novelTitle,
      names: chapterNames,
      total: totalNew,
    ));
  }

  @override
  Future<void> showNewChaptersSummary({
    required int novelCount,
    required int chapterCount,
  }) async {
    summaries.add((novels: novelCount, chapters: chapterCount));
  }

  @override
  Future<void> showSweepProgress({
    required String novelTitle,
    required int current,
    required int total,
  }) async {
    progress.add((title: novelTitle, current: current, total: total));
  }

  @override
  Future<void> showSweepFailed({required int failedCount}) async =>
      sweepFailures.add(failedCount);

  final List<({String chapter, int current, int total})> downloadProgress = [];
  final List<({int completed, int failed})> downloadRuns = [];

  @override
  Future<void> showDownloadProgress({
    required String chapterName,
    required int current,
    required int total,
  }) async {
    downloadProgress.add((
      chapter: chapterName,
      current: current,
      total: total,
    ));
  }

  @override
  Future<void> showDownloadsComplete({
    required int completed,
    required int failed,
  }) async {
    downloadRuns.add((completed: completed, failed: failed));
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async {}
}
