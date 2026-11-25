// SnackBar helpers — distinguish "error toast that should replace any
// stale duplicate" from a "queued confirmation/info toast."
//
// Flutter's default `showSnackBar` enqueues bars FIFO and plays each
// for ~4 s. That's correct for confirmations (the user can scrub past
// 'Plugin A installed' → 'Plugin B installed') but wrong for refresh-
// failed errors that get fired twice by Riverpod's
// `AsyncLoading.copyWithPrevious(AsyncError)` intermediate state — the
// same generic 'Couldn't refresh' would play 8 s in a row.
//
// [showErrorSnackBar] is the right call for cache-aware error
// listeners (`ref.listen` snackbars on refresh failure). It clears any
// active/queued bar first so identical errors don't stack.
//
// Plain `messenger.showSnackBar(...)` (no extension method) is the right
// call for confirmations + informational notices (a 'this source is
// slow' hint shouldn't wipe a still-readable previous bar).
//
// We previously had a single `showOnlySnackBar` applied to every site
// — that wiped the in-flight slow-source notice on Source Detail
// whenever an unrelated loadMore-failed snackbar fired, and made three
// rapid dev-install confirmations only show the last. Splitting fixes
// both regressions.

import 'package:material_ui/material_ui.dart';

extension AppSnackBar on ScaffoldMessengerState {
  /// Use for ERROR toasts that should REPLACE any in-flight / queued
  /// bar — refresh-failed, load-more-failed, plugin-install-failed,
  /// repo-sync-failed, etc. Clears the queue first so the same error
  /// firing twice in quick succession (Riverpod's loading-from-error
  /// state preserves `hasError`) doesn't pile two identical toasts.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showErrorSnackBar(
    SnackBar bar,
  ) {
    clearSnackBars();
    return showSnackBar(bar);
  }
}
