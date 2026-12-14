// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Counts that ride on the bottom nav.
//
// The nav is permanent screen real estate that until now carried no
// information at all. Both reference apps use it: Mihon badges Updates
// with unseen updates and Browse with pending extension updates,
// LNReader badges Browse. These are the two numbers a reader actually
// wants at a glance — "is there anything new to read" and "is anything
// I installed out of date" — and both are already computed elsewhere in
// the app, so the badge is a second view of an existing number rather
// than a new query to keep in sync.
//
// A zero count renders NOTHING. A badge showing "0" is a permanent dot
// that trains the eye to ignore the corner where the real ones appear.

import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/database_provider.dart';
import '../core/settings/app_settings_service.dart';
import '../features/plugin_repos/ui/available_plugins_section.dart';
import '../features/updates/data/updates_providers.dart';

/// Which count a destination carries.
enum NavBadge { updates, extensionUpdates }

/// Updates the user has not seen yet — Mihon's "unseen updates" count:
/// unread chapters from the Updates feed that arrived after the user last
/// looked at the Updates tab ([updatesSeenAtProvider], stamped by the shell
/// on entering and on leaving it). Opening Updates clears it.
///
/// It is the feed's own filter ([updatesFilter]) plus "after the last
/// look", never a similar query of its own. Counting `inLibrary AND
/// !isRead` — the whole unread BACKLOG — once wore a permanent "99+" over
/// a screen with nothing on it; counting every unread update made the
/// badge outlive the visit that showed them.
///
/// Counted in SQL rather than by loading rows: a large library would
/// otherwise materialise thousands of chapters to produce one integer.
final unreadUpdatesCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final cutoff = ref.watch(updatesCutoffProvider);
  final settings = ref.watch(appSettingsServiceProvider);

  Stream<int> countSince(DateTime? seenAt) {
    final count = db.chapters.id.count();
    var filter = updatesFilter(db, cutoff);
    if (seenAt != null) {
      filter = filter & db.chapters.dateFetch.isBiggerThanValue(seenAt);
    }
    final query =
        db.selectOnly(db.chapters).join([
            innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
          ])
          ..addColumns([count])
          ..where(filter);
    return query.watch().map(
      (rows) => rows.isEmpty ? 0 : (rows.first.read(count) ?? 0),
    );
  }

  // One stream, re-pointed whenever the "last look" moves: the latest
  // look wins, and the previous count query is cancelled. (A second
  // provider for the look made this one rebuild mid-load.)
  StreamSubscription<DateTime?>? looks;
  StreamSubscription<int>? counts;
  final out = StreamController<int>();
  out.onListen = () {
    looks = settings.watchUpdatesSeenAt().distinct().listen((seenAt) {
      unawaited(counts?.cancel());
      counts = countSince(seenAt).listen(out.add, onError: out.addError);
    }, onError: out.addError);
  };
  out.onCancel = () async {
    await counts?.cancel();
    await looks?.cancel();
  };
  ref.onDispose(out.close);
  return out.stream;
});

/// Installed plugins with a newer version in an enabled repo — the same
/// list Browse › Extensions shows under "Update available".
final extensionUpdatesCountProvider = Provider<int>(
  (ref) => ref.watch(pendingPluginUpdatesProvider).length,
);

/// Reads the count for [badge], or 0 when there is nothing to show.
int watchNavBadgeCount(WidgetRef ref, NavBadge badge) => switch (badge) {
  NavBadge.updates => ref.watch(unreadUpdatesCountProvider).valueOrNull ?? 0,
  NavBadge.extensionUpdates => ref.watch(extensionUpdatesCountProvider),
};

/// The little count blob on a nav destination.
///
/// Caps at "99+" — past that the exact number tells the user nothing
/// they don't already know, and an unbounded label would push the blob
/// wider than the tile it sits on.
class NavBadgeDot extends StatelessWidget {
  const NavBadgeDot({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 16),
      height: 16,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(99),
      ),
      alignment: Alignment.center,
      child: Text(
        count > 99 ? '99+' : '$count',
        style: TextStyle(
          color: scheme.onPrimary,
          fontSize: 9.5,
          height: 1.1,
          fontWeight: FontWeight.w700,
          // Digits in a fixed-width blob: proportional figures make the
          // badge jitter as the count ticks over.
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
