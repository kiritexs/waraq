// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where a tapped notification takes the user.
//
// Every notification the app posts carries a JSON payload saying what it
// is about; this turns one into a place in the app. Pure, so the mapping
// is tested without a platform channel — and a payload it does not know
// (an old build's, a future build's) maps to nothing rather than to the
// wrong screen.

import 'dart:convert';

/// Where to go: [go] switches tab (replacing the stack), then [push] opens
/// a screen on top, so Back from it lands somewhere sensible.
typedef NotificationRoute = ({String? go, String? push});

/// The route for [payload], or null when there is nowhere to go.
NotificationRoute? notificationRouteFor(String? payload) {
  if (payload == null || payload.isEmpty) return null;
  final Object? json;
  try {
    json = jsonDecode(payload);
  } on FormatException {
    return null;
  }
  if (json is! Map) return null;
  switch (json['type']) {
    case 'novel':
      final id = json['id'];
      // Over the current tab: Back returns to wherever the user was.
      return id is int ? (go: null, push: '/novel/$id') : null;
    case 'updates':
      return (go: '/updates', push: null);
    case 'updateErrors':
      return (go: '/updates', push: kUpdateErrorsRoute);
    case 'downloads':
      return (go: null, push: '/more/downloads');
  }
  return null;
}

/// The update errors screen.
const String kUpdateErrorsRoute = '/updates/errors';
