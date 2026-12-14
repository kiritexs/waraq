// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where a tapped notification goes. A payload the app does not know must
// go NOWHERE rather than somewhere wrong.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/notifications/notification_routes.dart';

void main() {
  test('a novel opens over the current tab', () {
    expect(notificationRouteFor('{"type":"novel","id":7}'), (
      go: null,
      push: '/novel/7',
    ));
  });

  test('new-chapter summary goes to Updates', () {
    expect(notificationRouteFor('{"type":"updates"}'), (
      go: '/updates',
      push: null,
    ));
  });

  test('a failure report opens the errors over Updates', () {
    expect(notificationRouteFor('{"type":"updateErrors"}'), (
      go: '/updates',
      push: kUpdateErrorsRoute,
    ));
  });

  test('a downloads notification opens the queue', () {
    expect(notificationRouteFor('{"type":"downloads"}'), (
      go: null,
      push: '/more/downloads',
    ));
  });

  test('unknown, malformed or empty payloads go nowhere', () {
    for (final p in [
      null,
      '',
      'not json',
      '[1]',
      '{"type":"later-feature"}',
      '{"type":"novel","id":"7"}',
    ]) {
      expect(notificationRouteFor(p), isNull, reason: p);
    }
  });
}
