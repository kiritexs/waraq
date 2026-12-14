// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Notifications are written in the language the app is in.
//
// Every one of them — new chapters, the update sweep, downloads — and the
// Android channel names shown in system settings used to be English
// literals, in an Arabic-first app. They also have to follow a change of
// language without a restart, which for the channels means re-creating
// them: Android fixes a channel's name when it is created.

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/notifications/notification_service.dart';

class _FakeAndroid extends Fake
    implements AndroidFlutterLocalNotificationsPlugin {
  final Map<String, AndroidNotificationChannel> channels = {};

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel notificationChannel,
  ) async => channels[notificationChannel.id] = notificationChannel;
}

class _FakePlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final _FakeAndroid android = _FakeAndroid();
  final List<({String? title, String? body})> posted = [];

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async => true;

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => android is T ? android as T : null;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async => posted.add((title: title, body: body));
}

void main() {
  late _FakePlugin plugin;
  late Locale locale;
  late LocalNotificationService service;

  setUp(() async {
    plugin = _FakePlugin();
    locale = const Locale('ar');
    service = LocalNotificationService(
      plugin: plugin,
      locale: () async => locale,
    );
    await service.init();
  });

  test('posts in Arabic for an Arabic reader', () async {
    await service.showDownloadsComplete(completed: 3, failed: 0);
    await service.showSweepFailed(failedCount: 2);

    expect(plugin.posted[0].title, 'اكتملت التنزيلات');
    expect(plugin.posted[0].body, 'نُزِّلت 3 فصول');
    expect(plugin.posted[1].title, 'لم تستجب بعض المصادر');
    expect(plugin.posted[1].body, 'تعذّر فحص روايتين');
  });

  test('names the channels in system settings in Arabic', () async {
    expect(
      plugin.android.channels[NotificationChannels.newChapters]?.name,
      'فصول جديدة',
    );
    expect(
      plugin.android.channels[NotificationChannels.downloads]?.name,
      'التنزيلات',
    );
  });

  test('follows a change of language on the next post, channels too', () async {
    locale = const Locale('en');

    await service.showNewChaptersSummary(novelCount: 1, chapterCount: 4);

    expect(plugin.posted.single.title, 'New chapters');
    expect(plugin.posted.single.body, '4 chapters in 1 novel');
    expect(
      plugin.android.channels[NotificationChannels.newChapters]?.name,
      'New chapters',
      reason: 'system settings kept the old language',
    );
  });

  test('a long chapter list is summarised in the reader\'s language', () async {
    await service.showNewChapters(
      novelId: 1,
      novelTitle: 'رواية',
      chapterNames: [for (var i = 1; i <= 8; i++) 'الفصل $i'],
      totalNew: 8,
    );

    expect(plugin.posted.single.body!.split('\n').last, '+ 3 أخرى');
  });
}
