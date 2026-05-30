// Convenience extension that replaces the currently-shown / queued
// snackbar with a new one instead of letting them stack.
//
// Flutter's default `showSnackBar` enqueues bars FIFO and plays each
// for its full duration (~4 s) one after the other. For our refresh
// error UX that means a single failed refresh could trigger TWO
// snackbars (Riverpod fires `ref.listen` once on the
// `AsyncLoading.copyWithPrevious(AsyncError)` intermediate state AND
// again on the final `AsyncError.copyWithPrevious(...)` transition);
// a few rapid Retry taps could stack five+. From the user's seat that
// reads as "the app keeps yelling at me about the same problem."
//
// Every error/warning snackbar site in the app uses
// [showOnlySnackBar] instead of the raw [ScaffoldMessengerState.showSnackBar]
// so the most recent message always wins. The bar's own
// auto-dismiss timer still runs — we only cap the QUEUE, not the
// dismiss timing.

import 'package:flutter/material.dart';

extension AppSnackBar on ScaffoldMessengerState {
  /// Shows [bar] after clearing any in-flight / queued snackbars.
  /// Returns the controller for the new bar so callers can `await`
  /// `.closed` if they need to react to the dismissal.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showOnlySnackBar(
    SnackBar bar,
  ) {
    clearSnackBars();
    return showSnackBar(bar);
  }
}
