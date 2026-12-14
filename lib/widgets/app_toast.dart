// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Toast cards — the app's one way to report a result or an error
// (direction C).
//
// A toast is a rounded card floating above the bottom bar: errors in the
// error container colours, everything else on the inverse surface. Up to
// three stack, newest at the bottom; each leaves on its own timer, by a
// sideways swipe, or by a screen reader's dismiss action.
//
// One host SnackBar per ScaffoldMessenger carries the whole stack. That
// keeps Flutter's placement (above a Scaffold's bottom bar and the
// floating nav, clear of the keyboard and the system insets) instead of
// re-deriving it in an overlay; the cards inside are ours.
//
// Every message in the app goes through here — a plain `showSnackBar`
// would queue BEHIND the host and mix two looks.
//
// Same message twice (Riverpod re-delivers an error while refreshing from
// one) refreshes the card instead of stacking a copy: the guarantee the old
// `showErrorSnackBar` gave by clearing the queue.

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import '../core/theme/theme_tokens.dart';

/// Most toasts on screen at once; the oldest leaves for a newer one.
const int kMaxToasts = 3;

/// Widest a toast gets — the same column as a sheet
/// (`kAppSheetMaxWidth`), so on a tablet or desktop window the cards sit
/// centred at a readable width instead of stretching edge to edge.
const double kToastMaxWidth = 440;

enum AppToastKind { info, error }

/// One message. Immutable; build a new one per message.
@immutable
class AppToast {
  const AppToast({
    required this.message,
    this.kind = AppToastKind.info,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.duration,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'an action needs both a label and a callback',
       );

  final String message;
  final AppToastKind kind;

  /// Defaults by kind: an error mark, or an info mark.
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A lifetime that is part of the message's meaning — "press back again
  /// to exit" is only true for the double-back window. Null: the default.
  final Duration? duration;

  bool get isError => kind == AppToastKind.error;

  /// How long it stays, or null for "until dismissed".
  ///
  /// [duration] when given. Otherwise: a toast with an action (Undo,
  /// Retry) stays 8 s — and, for a screen-reader user, until they dismiss
  /// it: reaching a control takes a screen-reader user longer than any
  /// fixed time (WCAG 2.2.1), and an Undo that expired mid-swipe is a
  /// permanent loss. Errors stay 6 s, notices 4 s, doubled with a screen
  /// reader.
  Duration? lifetime({required bool accessible}) {
    if (duration case final d?) return d;
    if (onAction != null) return accessible ? null : const Duration(seconds: 8);
    final base = isError
        ? const Duration(seconds: 6)
        : const Duration(seconds: 4);
    return accessible ? base * 2 : base;
  }

  /// The same message again. Only when it would DO the same thing too:
  /// two "Repository removed" toasts with different Undo callbacks undo
  /// different repositories, and replacing one would lose its Undo. A
  /// method tear-off (`_refresh`) compares equal to itself, so repeated
  /// "Couldn't refresh — Retry" toasts still collapse into one.
  bool _sameAs(AppToast other) =>
      other.kind == kind &&
      other.message == message &&
      other.onAction == onAction;
}

extension AppToasts on ScaffoldMessengerState {
  /// Shows [toast] on this messenger's stack.
  void showToast(AppToast toast) => _ToastStack.of(this).add(toast);

  /// A failure, optionally with a way out (Retry, View).
  void showErrorToast(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => showToast(
    AppToast(
      message: message,
      kind: AppToastKind.error,
      actionLabel: actionLabel,
      onAction: onAction,
    ),
  );

  /// A result or a notice.
  void showInfoToast(
    String message, {
    IconData? icon,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) => showToast(
    AppToast(
      message: message,
      icon: icon,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
    ),
  );

  /// Something already done that can be taken back. [undoLabel] comes from
  /// the caller: the messenger sits above the app's localizations.
  void showUndoToast(
    String message, {
    required String undoLabel,
    required VoidCallback onUndo,
  }) => showToast(
    AppToast(
      message: message,
      icon: Icons.check_circle_outline,
      actionLabel: undoLabel,
      onAction: onUndo,
    ),
  );

  /// Removes every toast at once (a screen whose messages no longer apply).
  void clearToasts() => _ToastStack.of(this).clear();
}

class _ToastEntry {
  _ToastEntry(this.toast, this.key);

  final AppToast toast;
  final Key key;

  /// When a card first showed this toast. A messenger draws its host bar
  /// on EVERY page's Scaffold — the page underneath too, offstage, with
  /// its animations paused — and a page pushed later builds its own copy.
  /// Each copy is a new card. Without a shared record, the copy beneath
  /// ran its paused entrance when the user came back (a source's error
  /// seemed to come twice: on its page, then on the screen returned to),
  /// and a screen reader announced it again.
  DateTime? shownAt;

  /// When this toast leaves; null until first shown, and for one that stays
  /// until dismissed. Kept here, not in the card, for the same reason.
  DateTime? deadline;
  bool timed = false;
}

/// The toasts of one messenger, and the host SnackBar that shows them.
class _ToastStack extends ChangeNotifier {
  _ToastStack(this.messenger);

  static final Expando<_ToastStack> _stacks = Expando<_ToastStack>();

  static _ToastStack of(ScaffoldMessengerState messenger) =>
      _stacks[messenger] ??= _ToastStack(messenger);

  final ScaffoldMessengerState messenger;
  final List<_ToastEntry> entries = [];
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _bar;

  /// Bumped whenever a host bar stops being THE host. A closing bar keeps
  /// showing the cards it had (they slide out with it) instead of
  /// following the stack — a toast arriving mid-exit would otherwise show
  /// in the closing bar AND the next one.
  int _generation = 0;

  bool isHost(int generation) => generation == _generation && _bar != null;

  void add(AppToast toast) {
    // The same message again replaces its card: same key, so the card
    // keeps its place in the tree (no second fade-in), but a new entry, so
    // the card restarts its clock.
    _ToastEntry? same;
    for (final e in entries) {
      if (e.toast._sameAs(toast)) same = e;
    }
    if (same != null) entries.remove(same);
    entries.add(_ToastEntry(toast, same?.key ?? UniqueKey()));
    while (entries.length > kMaxToasts) {
      entries.removeAt(0);
    }
    _ensureHost();
    notifyListeners();
  }

  void remove(_ToastEntry entry) {
    if (!entries.remove(entry)) return;
    if (entries.isEmpty) _closeHost();
    notifyListeners();
  }

  void clear() {
    entries.clear();
    _closeHost();
    notifyListeners();
  }

  /// Closes the host bar — unless its messenger is gone (an app rebuilt
  /// with a new messenger), whose bars went with it.
  void _closeHost() {
    if (messenger.mounted) _bar?.close();
    _bar = null;
    _generation++;
  }

  void _ensureHost() {
    if (_bar != null || !messenger.mounted) return;
    // A phone gets the full width less the gutters. Anything wider gets
    // the sheet column, at the bottom END corner — not centred: centred on
    // the window it sat across the divider of a two-pane screen (Settings,
    // Novel details), half over each pane, and the end is the page pane's
    // side in both directions. A margin, not a width: the host is
    // transparent but still takes taps, so it must be only as wide as the
    // cards or it would block clicks on the content beside them.
    //
    // Measured on the Scaffold the bar will sit in, not the window: on a
    // desktop the shell's content Scaffold stands beside the navigation
    // rail, and margins worked out from the window's width left the cards
    // a sliver ("Nothing / to clean / up.").
    final screen =
        _hostScaffoldWidth(messenger) ??
        MediaQuery.maybeSizeOf(messenger.context)?.width;
    final wide = screen != null && screen - AppSpacing.md * 2 > kToastMaxWidth;
    // The SnackBar resolves its margin as left-to-right whatever the app's
    // direction, so the end side is worked out here.
    final rtl = Directionality.maybeOf(messenger.context) == TextDirection.rtl;
    final far = wide ? screen - kToastMaxWidth - AppSpacing.md : AppSpacing.md;
    final bar = messenger.showSnackBar(
      SnackBar(
        content: _ToastStackView(stack: this, generation: _generation),
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: EdgeInsets.fromLTRB(
          rtl ? AppSpacing.md : far,
          0,
          rtl ? far : AppSpacing.md,
          AppSpacing.sm,
        ),
        shape: const RoundedRectangleBorder(),
        behavior: SnackBarBehavior.floating,
        // The cards keep their own time; the host lives while any is left.
        duration: const Duration(days: 1),
        dismissDirection: DismissDirection.none,
      ),
    );
    _bar = bar;
    // Closed by someone else (another screen cleared the messenger): the
    // cards went with it, so forget them rather than show them later.
    unawaited(
      bar.closed.then((_) {
        if (!identical(_bar, bar)) return;
        _bar = null;
        _generation++;
        entries.clear();
        notifyListeners();
      }),
    );
  }
}

/// Width of the Scaffold a host bar shows in: the top page's root
/// Scaffold under [messenger]. A messenger draws its bars on root
/// Scaffolds only (one with no Scaffold above it), so the walk stops at
/// each Scaffold it meets; the last one in tree order belongs to the
/// top-most route. Null before anything is laid out.
double? _hostScaffoldWidth(ScaffoldMessengerState messenger) {
  double? width;
  void visit(Element element) {
    if (element is StatefulElement && element.state is ScaffoldState) {
      final box = element.renderObject;
      if (box is RenderBox && box.hasSize) width = box.size.width;
      return;
    }
    element.visitChildren(visit);
  }

  (messenger.context as Element).visitChildren(visit);
  return width;
}

class _ToastStackView extends StatefulWidget {
  const _ToastStackView({required this.stack, required this.generation});

  final _ToastStack stack;
  final int generation;

  @override
  State<_ToastStackView> createState() => _ToastStackViewState();
}

class _ToastStackViewState extends State<_ToastStackView> {
  late List<_ToastEntry> _shown = List.of(widget.stack.entries);

  @override
  void initState() {
    super.initState();
    widget.stack.addListener(_follow);
  }

  @override
  void dispose() {
    widget.stack.removeListener(_follow);
    super.dispose();
  }

  /// Follows the stack while this bar is the host. Once it is closing, it
  /// keeps the cards it last had, so they leave WITH the bar (instead of
  /// vanishing before it slides) and a newer toast is not drawn twice.
  void _follow() {
    if (!widget.stack.isHost(widget.generation)) return;
    setState(() => _shown = List.of(widget.stack.entries));
  }

  @override
  Widget build(BuildContext context) {
    final stack = widget.stack;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.short;
    return AnimatedSize(
      duration: motion,
      curve: AppMotion.easeOut,
      alignment: AlignmentDirectional.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, entry) in _shown.indexed)
            Padding(
              key: entry.key,
              padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.sm),
              child: _ToastCard(
                entry: entry,
                motion: motion,
                // This card's entry, captured now — an index looked up
                // later could name a different card by then.
                onDismiss: () => stack.remove(entry),
              ),
            ),
        ],
      ),
    );
  }
}

/// One card. Its timer lives here, in the widget, so it stops with the
/// card — a card that left (trimmed, cleared, its app gone) has no timer
/// left running. The deadline it runs to lives on the entry.
class _ToastCard extends StatefulWidget {
  const _ToastCard({
    required this.entry,
    required this.motion,
    required this.onDismiss,
  });

  final _ToastEntry entry;
  final Duration motion;
  final VoidCallback onDismiss;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard> {
  Timer? _clock;

  bool _started = false;

  /// True when this card is the toast's own entrance: on a page the user
  /// can see, as the toast arrives. A copy on a covered page, or on a page
  /// opened later, is drawn in place and not announced again.
  bool _fresh = false;

  /// Runs the card's clock to its entry's deadline — set on the toast's
  /// first appearance, so a card rebuilt elsewhere keeps the time left
  /// rather than starting over.
  void _startClock() {
    _started = true;
    _clock?.cancel();
    final entry = widget.entry;
    if (!entry.timed) {
      entry.timed = true;
      final lifetime = entry.toast.lifetime(
        accessible: MediaQuery.accessibleNavigationOf(context),
      );
      // Null: stays until dismissed (an action, for a screen-reader user).
      entry.deadline = lifetime == null ? null : clock.now().add(lifetime);
    }
    final deadline = entry.deadline;
    if (deadline == null) {
      _clock = null;
      return;
    }
    final left = deadline.difference(clock.now());
    _clock = Timer(
      left.isNegative ? Duration.zero : left,
      () => widget.onDismiss(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      final entry = widget.entry;
      final now = clock.now();
      final arriving =
          entry.shownAt == null ||
          now.difference(entry.shownAt!) < widget.motion;
      entry.shownAt ??= now;
      // Paused tickers mean a covered page: its copy must not enter later.
      _fresh = arriving && TickerMode.valuesOf(context).enabled;
      _startClock();
    }
  }

  @override
  void didUpdateWidget(_ToastCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The same message shown again: a new entry, a fresh lifetime. Same
    // key, so the card stays in place — no second entrance.
    if (!identical(oldWidget.entry, widget.entry)) {
      widget.entry.shownAt ??= clock.now();
      _startClock();
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final motion = widget.motion;
    final onDismiss = widget.onDismiss;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final toast = entry.toast;
    final background = toast.isError
        ? scheme.errorContainer
        : scheme.inverseSurface;
    final foreground = toast.isError
        ? scheme.onErrorContainer
        : scheme.onInverseSurface;
    final actionColor = toast.isError
        ? scheme.onErrorContainer
        : scheme.inversePrimary;
    final icon =
        toast.icon ??
        (toast.isError ? Icons.error_outline : Icons.info_outline);

    return TweenAnimationBuilder<double>(
      // Already shown on another screen: in place, not entering again.
      tween: Tween(begin: _fresh ? 0 : 1, end: 1),
      duration: motion,
      curve: AppMotion.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * AppSpacing.md),
          child: child,
        ),
      ),
      child: Dismissible(
        key: ValueKey(entry),
        direction: DismissDirection.horizontal,
        onDismissed: (_) => onDismiss(),
        child: Semantics(
          container: true,
          // Announced once, not again when it follows the user back.
          liveRegion: _fresh,
          onDismiss: onDismiss,
          child: Material(
            color: background,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(AppRadius.bottomSheet),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  toast.actionLabel == null ? AppSpacing.lg : AppSpacing.xs,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      // Grows with the text (capped), as the message does.
                      size: MediaQuery.textScalerOf(
                        context,
                      ).scale(18).clamp(18, 18 * 1.6),
                      color: foreground,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Text(
                          toast.message,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: foreground,
                          ),
                        ),
                      ),
                    ),
                    if (toast.actionLabel != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: actionColor,
                          textStyle: theme.textTheme.labelLarge,
                          minimumSize: const Size.square(
                            kMinInteractiveDimension,
                          ),
                        ),
                        onPressed: () {
                          onDismiss();
                          toast.onAction!();
                        },
                        child: Text(toast.actionLabel!),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
