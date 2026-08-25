// Counts that ride on the bottom nav.
//
// The nav is permanent screen real estate that until now carried no
// information at all. Both reference apps use it: Mihon badges Updates
// with unread chapters and Browse with pending extension updates,
// LNReader badges Browse. These are the two numbers a reader actually
// wants at a glance — "is there anything new to read" and "is anything
// I installed out of date" — and both are already computed elsewhere in
// the app, so the badge is a second view of an existing number rather
// than a new query to keep in sync.
//
// A zero count renders NOTHING. A badge showing "0" is a permanent dot
// that trains the eye to ignore the corner where the real ones appear.

import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/database.dart';
import '../core/database/database_provider.dart';
import '../features/plugin_repos/ui/available_plugins_section.dart';

/// Which count a destination carries.
enum NavBadge { updates, extensionUpdates }

/// Unread chapters across library novels — the same set the Updates
/// screen lists.
///
/// Counted in SQL rather than by loading rows: a large library with a
/// few thousand unread chapters would otherwise materialise all of them
/// to produce one integer, on every rebuild of the nav.
final unreadUpdatesCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final count = db.chapters.id.count();
  final query =
      db.selectOnly(db.chapters).join([
          innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
        ])
        ..addColumns([count])
        ..where(
          db.novels.inLibrary.equals(true) & db.chapters.isRead.equals(false),
        );

  return query.watch().map(
    (rows) => rows.isEmpty ? 0 : (rows.first.read(count) ?? 0),
  );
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
