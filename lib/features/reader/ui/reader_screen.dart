// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reader screen — Phase 3 MVP.
//
// Full-screen route (outside the shell) at
// `/reader/:chapterId`. Reached by tapping a chapter row on Novel
// Details. Resolves direction from `novel.language` and wraps the whole
// scaffold in `Directionality` so the AppBar back-arrow + scroll
// physics flip on RTL languages too.
//
// MVP scope (this iteration):
//   - Chapter title block + paragraphs in a vertical scroll
//   - Top AppBar with back arrow + chapter name (auto-hide deferred)
//   - Marks chapter as read once scroll passes 95 %
//   - Persists scroll fraction on dispose so reopen restores position
//   - Cache-aware error UX (inline ErrorState on first load, toast
//     when prior text is on screen)
//
// Polish deferred to later Reader iterations:
//   - Reader settings sheet (theme preset, font family, font size,
//     line height, paragraph spacing, margin, justify, auto-advance)
//   - Bundled reader fonts (Noto Naskh Arabic, Amiri, Tajawal, Cairo,
//     Lora, Merriweather, Inter, Open Sans)
//   - Hybrid auto-hide app bar (visible 3 s on open then auto-hide;
//     tap to toggle; hide on scroll start)
//   - Bottom app bar (prev / N/M counter / settings / bookmark / next)
//   - Next-chapter inline-load card
//   - Long-press context menu (copy / highlight / search / bookmark)
//   - Paragraph-index + intra-paragraph offset scroll persistence
//   - `super_sliver_list` for virtualization (currently using ListView
//     which is fine for typical chapter sizes; revisit at the perf
//     pass in Phase 6.5)

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:super_sliver_list/super_sliver_list.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/chapter_body.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/window/desktop_window.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/menu_item_row.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/guarded_network_image.dart';
import '../../../widgets/network_aware_loader.dart';
import '../../../widgets/plugin_error_toast.dart';
import '../../cloudflare/ui/cloudflare_error_state.dart';
import 'dart:typed_data';

import '../../../core/theme/theme_tokens.dart';
import '../../../core/network/url_guard.dart';
import '../../downloads/data/chapter_store.dart';
import '../../downloads/data/storage_location_service.dart';
import '../../downloads/data/download_service.dart';
import '../../webview/ui/site_webview_screen.dart';
import '../data/immersive_mode.dart';
import '../data/reader_notifier.dart';
import 'chapter_image_cache.dart';
import 'reader_bottom_bar.dart';
import 'reader_measure.dart';
import 'reader_chapters_sheet.dart';
import 'reader_settings_sheet.dart';
import 'reader_status_line.dart';

/// A place in a chapter: the list item at the top of the screen (0 is the
/// title block, then the chapter's blocks) and how far into it, 0..1.
typedef ReadingAnchor = ({int item, double into});

/// Space above the title block. Named because the reading position is
/// worked out from it (see `_currentAnchor`).
const double _kReaderListTopPadding = AppSpacing.lg;

/// How long the reader keeps the screen awake after the last touch,
/// scroll or key press. Past it the system's own screen timeout applies,
/// so a chapter left open on a table does not hold the screen on for
/// hours.
const Duration kReaderAwakeIdle = Duration(minutes: 10);

/// Takes ([on]) or releases the screen wakelock. A test swaps it to see
/// what the reader asks for; the platform plugin is not there in tests.
@visibleForTesting
Future<void> Function(bool on) readerWakelock = _platformWakelock;

Future<void> _platformWakelock(bool on) =>
    on ? WakelockPlus.enable() : WakelockPlus.disable();

/// Where a link in a chapter's text points, or null when it should not be
/// opened.
///
/// Resolved against the chapter's own URL, since sources write relative
/// links. Web links only: a chapter is third-party content, and a
/// `javascript:` or `intent:` link in it is not something to hand to the
/// operating system.
Uri? resolveChapterLink(String href, String chapterUrl) {
  final Uri target;
  try {
    target = Uri.parse(chapterUrl).resolve(href.trim());
  } on FormatException {
    return null;
  }
  return target.isScheme('http') || target.isScheme('https') ? target : null;
}

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.chapterId});

  final int chapterId;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen>
    with PluginErrorToastMixin<ReaderScreen>, WidgetsBindingObserver {
  final _scrollController = ScrollController();

  /// The chapter's list, by item: which paragraph is at the top of the
  /// screen, and the jump back to it. See [ReadingPositions].
  final _listController = ListController();

  /// Where the reader is, to the paragraph — kept current on every scroll
  /// for the same reason as [_lastFraction]: by `dispose` the list is
  /// detached and can no longer be asked.
  ReadingAnchor? _lastAnchor;

  /// True while [_restoreAnchor] is jumping, so [_onScroll] does not take
  /// the jump for the reader scrolling down and hide the chrome.
  bool _restoring = false;

  Timer? _saveDebounce;

  /// Captured DB handle (a keepAlive singleton). Scroll-position writes
  /// go through this directly rather than `ref.read(...notifier)` — the
  /// debounce can fire (and dispose flushes) after the auto-disposing
  /// reader notifier is torn down, where reading `ref` would throw.
  AppDatabase? _db;

  bool _markedAsRead = false;
  bool _initialScrollRestored = false;
  bool _historyRecorded = false;

  /// Last scroll fraction seen by [_onScroll]. Tracked as a plain field
  /// because `dispose` CANNOT read it back off the controller: the
  /// Scrollable detaches before `dispose` runs, so `hasClients` is already
  /// false there and any position-based save is silently skipped (the old
  /// `_flushScrollSave` was dead code for exactly this reason — pop the
  /// reader and your place was lost).
  double _lastFraction = 0;

  /// Whether [_onScroll] ever ran against a REAL scrollable extent.
  ///
  /// Load-bearing: `_onScroll` bails early when `maxScrollExtent <= 0`,
  /// which is the case for a chapter that failed to load, one shorter than
  /// the viewport, or a pop before layout settles. Without this flag the
  /// dispose-time save would write `_lastFraction`'s initial 0 in exactly
  /// those cases and DESTROY a previously saved reading position.
  bool _sawScroll = false;

  /// Whole-percent read position, or null when the chapter is shorter
  /// than the viewport (nothing meaningful to report). Stored as an INT
  /// on purpose: the setState below only fires when the rounded value
  /// actually changes, so a chapter costs at most 100 rebuilds of the
  /// bottom bar instead of one per scroll frame.
  int? _progressPercent;

  /// Time actually spent with this chapter on screen.
  ///
  /// A Stopwatch rather than two timestamps because it has to PAUSE:
  /// counting the hours a phone sat in a pocket with the app backgrounded
  /// would turn "time read" into "time since you opened it", which is a
  /// statistic nobody wants.
  final _readingTime = Stopwatch();

  /// Novel this chapter belongs to, captured once state loads.
  ///
  /// The dispose-time flush keys on the NOVEL, not the chapter, because
  /// `recordOpen` keeps one History row per novel: navigating to the
  /// next chapter deletes the previous chapter's row, so a
  /// chapter-keyed update running from dispose would find nothing and
  /// silently drop the session.
  int? _novelId;

  /// Auto-hide chrome: AppBar + floating dock slide out on
  /// scroll-down (reading forward), back in on scroll-up. Always
  /// visible near the top of the chapter. Tap on the body toggles.
  /// Pocket / Twitter / Medium pattern — distraction-free reading.
  bool _chromeVisible = true;
  double _lastScrollOffset = 0;

  /// Snapshot of the reader theme preset, read once at mount via a
  /// post-frame callback.  We deliberately do NOT `ref.watch` the
  /// `readerThemePresetProvider` Stream — subscribing keeps the
  /// Drift stream alive across the whole reader lifecycle, which
  /// makes `pumpAndSettle` hang in widget tests (no stable point).
  /// Changes made in the in-reader sheet still repaint live: its
  /// callbacks write the setting AND this field.
  ReaderThemePreset _readerPreset = ReaderThemePreset.followApp;

  /// Snapshots of every reader setting — read once on mount, live-
  /// updated from the in-reader settings sheet's onChange callbacks
  /// (sheet writes to the service AND back into these via setState).
  int _readerFontSize = 18;
  double _readerLineHeight = 1.7;
  double _readerParagraphSpacing = 0.7;
  ReaderTextAlign _readerTextAlign = ReaderTextAlign.start;
  ReaderMargin _readerMargin = ReaderMargin.normal;
  ReaderTextWidth _readerTextWidth = ReaderTextWidth.normal;

  /// The measured width of one character of this chapter, as a fraction
  /// of the font size, and what it was measured for — chapter, its text,
  /// size and direction. Laid out once per change, not every frame.
  double _glyphEm = kReaderGlyphEm;
  Object? _glyphEmKey;
  bool _keepScreenOn = true;
  bool _hideHarakat = false;
  bool _showClockBattery = true;

  /// The idle cut-off for the wakelock, and whether it is held now — see
  /// [_noteActivity].
  Timer? _awakeTimer;
  bool _awake = false;

  /// Whether the reader has put the desktop window into full screen
  /// (F11 or the top-bar button). Separate from [_immersive], which is
  /// Android's system bars following the reader's chrome: on desktop,
  /// going full screen every time the chrome hid on a scroll would
  /// resize the whole window under the reader.
  bool _desktopFullScreen = false;

  /// One-shot per load: the first-layout check that a chapter shorter
  /// than the screen gets counted as read and a long one shows its
  /// progress straight away. Reset with [_initialScrollRestored].
  bool _layoutChecked = false;
  Timer? _shortChapterTimer;

  /// Keys reach the reader through this; see [_keyBindings].
  final FocusNode _keyFocus = FocusNode(debugLabel: 'reader');

  /// Hide the SYSTEM bars along with the reader's own chrome.
  ///
  /// Mihon's model: one gesture takes the whole screen. Its
  /// `setMenuVisibility` shows the system bars when the menu appears and
  /// hides them when it goes, gated on a `fullscreen` preference that
  /// defaults on. Ours did half of that — the app's bars went, Android's
  /// stayed — so "distraction-free" still spent a clock and three
  /// buttons' worth of screen.
  bool _immersive = true;

  @override
  void initState() {
    super.initState();
    // A picture found missing while reading another chapter may have been
    // saved since — a chapter read online, then downloaded. Look again.
    chapterImageCache.clearMisses();
    WidgetsBinding.instance.addObserver(this);
    _readingTime.start();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final svc = ref.read(appSettingsServiceProvider);
      final preset = await svc.getReaderThemePreset();
      final fontSize = await svc.getReaderFontSize();
      final lineHeight = await svc.getReaderLineHeight();
      final paragraphSpacing = await svc.getReaderParagraphSpacing();
      final textAlign = await svc.getReaderTextAlign();
      final margin = await svc.getReaderMargin();
      final textWidth = await svc.getReaderTextWidth();
      final keepScreenOn = await svc.getReaderKeepScreenOn();
      final immersive = await svc.getReaderImmersive();
      final hideHarakat = await svc.getReaderHideHarakat();
      final showClockBattery = await svc.getReaderShowClockBattery();
      if (!mounted) return;
      _setKeepScreenOn(keepScreenOn);
      setState(() {
        _immersive = immersive;
        _hideHarakat = hideHarakat;
        _showClockBattery = showClockBattery;
        _readerPreset = preset;
        _readerFontSize = fontSize;
        _readerLineHeight = lineHeight;
        _readerParagraphSpacing = paragraphSpacing;
        _readerTextAlign = textAlign;
        _readerMargin = margin;
        _readerTextWidth = textWidth;
      });
      // Applied after the snapshot lands, so a reader opened with the
      // chrome already hidden is right on the first frame.
      _applySystemBars();
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    // Best-effort scroll save on pop — the 2 s debounce may not have fired
    // if the user scrolls then immediately pops. Persist the tracked
    // fraction rather than re-reading the (already detached) controller.
    // `_persistFraction` writes through the captured `_db` handle, so it is
    // safe after the auto-disposing notifier is gone.
    // FIRST, ahead of everything else in here. This is the only
    // teardown step whose failure is process-wide — a reader that exits
    // without it leaves the WHOLE APP with no system bars — and the
    // statements below, while individually guarded, are not worth
    // betting the app's chrome on.
    _restoreSystemBars();
    // Same reasoning on desktop: the reader must never leave the window
    // in full screen for the screens that come after it.
    if (_desktopFullScreen) _setDesktopFullScreen(false);
    _shortChapterTimer?.cancel();
    _keyFocus.dispose();
    _persistPlace();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _listController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _readingTime.stop();
    _flushReadingTime();
    _awakeTimer?.cancel();
    // UNCONDITIONAL release — not `if (_keepScreenOn)`. If the user
    // turns the setting off mid-chapter, or the read fails partway
    // through initState, the flag and the actual OS wakelock can
    // disagree; releasing either way means a wakelock can never outlive
    // the reader. Disabling one that was never taken is a no-op.
    applyKeepScreenOn(false);
    super.dispose();
  }

  /// The strip at the bottom of the screen the reader must not write
  /// into: the system inset when the bars are up, the gesture region
  /// when they are not.
  ///
  /// These are NOT the same number in full screen. Hiding the bars zeroes
  /// `padding.bottom`, but the swipe-up region survives — it is how the
  /// user gets the bars back — so text placed there is both cramped
  /// against the bezel and sitting under a gesture that is not scrolling.
  double _bottomSafeStrip(BuildContext context) {
    // Aspect accessors, not `MediaQuery.of`. The whole-data dependency
    // re-runs this (very large) build on every textScaler, brightness,
    // keyboard-inset and accessibility change, where these two rebuild
    // only when the inset they name actually moves.
    final padding = MediaQuery.paddingOf(context).bottom;
    final gesture = MediaQuery.systemGestureInsetsOf(context).bottom;
    return padding > gesture ? padding : gesture;
  }

  /// One tap on the page: the reader's bars and the system's move
  /// together, which is the whole point of the mode.
  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    _applySystemBars();
  }

  /// Shows or hides the system bars for the current chrome state.
  ///
  /// Goes through a platform channel, not `SystemChrome` — see
  /// `immersive_mode.dart` for why the obvious call renders a black bar
  /// on this target SDK.
  void _applySystemBars() {
    // The window is process-wide but this widget is not: the reader's
    // own top bar can push Novel Details or the WebView ON TOP of a
    // still-mounted reader, and its lifecycle observer keeps firing
    // from under there. A covered reader must not decide what the
    // window looks like for the route above it.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    unawaited(setImmersiveMode(_immersive && !_chromeVisible));
  }

  /// Puts the system bars back, whatever state the reader was in.
  ///
  /// UNCONDITIONAL, for the same reason `applyKeepScreenOn(false)` is:
  /// if the setting changed mid-chapter, or the reader died partway
  /// through `initState`, the flag and the real window state can
  /// disagree — and the failure here is that the REST OF THE APP loses
  /// its status and navigation bars with no way to get them back.
  void _restoreSystemBars() {
    unawaited(setImmersiveMode(false));
  }

  /// Applies the keep-awake setting, swallowing platform failures.
  ///
  /// A wakelock is a nice-to-have: on a platform where it isn't
  /// supported (or the channel isn't ready yet) the reader must still
  /// open normally rather than throw on the way in.
  void applyKeepScreenOn(bool enabled) {
    unawaited(
      readerWakelock(enabled).catchError((Object e) {
        if (kDebugMode) debugPrint('[reader] wakelock unavailable: $e');
      }),
    );
  }

  /// Keeps the screen awake for [kReaderAwakeIdle] from now, when the
  /// setting is on. Called on every sign that someone is reading: a
  /// touch, a scroll, a key, the app coming back.
  void _noteActivity() {
    if (!_keepScreenOn) return;
    _awakeTimer?.cancel();
    _awakeTimer = Timer(kReaderAwakeIdle, () {
      _awake = false;
      applyKeepScreenOn(false);
    });
    if (!_awake) {
      _awake = true;
      applyKeepScreenOn(true);
    }
  }

  void _setKeepScreenOn(bool on) {
    _keepScreenOn = on;
    if (on) {
      _noteActivity();
    } else {
      _awakeTimer?.cancel();
      _awake = false;
      applyKeepScreenOn(false);
    }
  }

  /// Schedules a 2-second-debounced scroll-position save and triggers
  /// `markAsRead` once we've passed 95 % of the chapter. Also
  /// drives the auto-hide chrome — hide on scroll-down past a
  /// threshold, show on scroll-up, always show near scroll = 0.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    _noteActivity();
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) return;

    final fraction = pos.pixels / pos.maxScrollExtent;
    _lastFraction = fraction;
    _scheduleAnchorUpdate();
    _sawScroll = true;

    final pct = (fraction.clamp(0.0, 1.0) * 100).round();
    if (pct != _progressPercent) {
      setState(() => _progressPercent = pct);
    }

    if (!_markedAsRead && fraction >= 0.95) {
      _markReadOnce();
    } else {
      _saveDebounce?.cancel();
      // Only the precise place, which touches nothing anything watches.
      // The chapter's fraction — what Novel Details and the library read —
      // is written when the reader is left or the app goes to the
      // background (`_persistPlace`), not on every pause in scrolling.
      _saveDebounce = Timer(const Duration(seconds: 2), () {
        final anchor = _currentAnchor() ?? _lastAnchor;
        if (anchor != null) _persistAnchor(anchor);
      });
    }

    // Auto-hide chrome on direction-aware scroll — but not for the jump to
    // a saved place, which is not the reader scrolling.
    if (_restoring) {
      _lastScrollOffset = pos.pixels;
      return;
    }
    if (pos.pixels <= 24) {
      // Always visible near the top — no chrome to "uncover".
      if (!_chromeVisible) {
        setState(() => _chromeVisible = true);
        _applySystemBars();
      }
    } else {
      final delta = pos.pixels - _lastScrollOffset;
      if (delta > 12 && _chromeVisible) {
        setState(() => _chromeVisible = false);
        _applySystemBars();
      } else if (delta < -12 && !_chromeVisible) {
        setState(() => _chromeVisible = true);
        // EVERY transition has to move the system bars with the app's
        // own. This branch did not, and it is the commonest gesture in
        // the reader: scroll down to hide, scroll back up, and the top
        // bar and dock slid in over a screen that still had no status
        // or navigation bar — the exact half-immersive state the
        // feature exists to remove.
        _applySystemBars();
      }
    }
    _lastScrollOffset = pos.pixels;
  }

  /// Counts the chapter as read: the 95 % mark on a long chapter, or a
  /// short one that has sat whole on the screen (see [_checkLayoutOnce]).
  void _markReadOnce() {
    if (_markedAsRead) return;
    _markedAsRead = true;
    // Cancel any pending scroll-position save — a fully-read chapter
    // doesn't need a resume fraction, and this avoids a late write
    // racing the mark-as-read.
    _saveDebounce?.cancel();
    ref.read(readerProvider(widget.chapterId).notifier).markAsRead();
    unawaited(_pruneReadDownloads());
  }

  /// After the first layout of a loaded chapter.
  ///
  /// A chapter shorter than the screen never scrolls, so [_onScroll] —
  /// where the 95 % rule lives — never ran for it and it stayed unread
  /// forever, however many times it was opened. It is read the way a
  /// long one is: the whole of it has been on screen. Counted after a
  /// moment rather than on the first frame, so pictures still loading can
  /// make it scrollable first, in which case the scroll rule takes over.
  ///
  /// A long chapter gets its progress readout now instead of on the
  /// first scroll event, which left the bar without a percentage until
  /// the reader moved.
  void _checkLayoutOnce() {
    if (_layoutChecked) return;
    _layoutChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final pos = _scrollController.position;
      if (pos.maxScrollExtent > 0) {
        if (_progressPercent == null) {
          final fraction = (pos.pixels / pos.maxScrollExtent).clamp(0.0, 1.0);
          setState(() => _progressPercent = (fraction * 100).round());
        }
        return;
      }
      _shortChapterTimer?.cancel();
      _shortChapterTimer = Timer(const Duration(seconds: 2), () {
        if (!mounted || !_scrollController.hasClients) return;
        if (_scrollController.position.maxScrollExtent > 0) return;
        _markReadOnce();
      });
    });
  }

  /// Writes the scroll fraction straight to the `chapters` row via the
  /// captured DB handle. Safe to call from the debounce or `dispose`
  /// (doesn't touch the auto-disposing notifier's `ref`). Fire-and-forget
  /// — Drift queues the write.
  void _persistFraction(double fraction) {
    final db = _db;
    if (db == null) return;
    final chapterId = widget.chapterId;
    final clamped = fraction.isFinite ? fraction.clamp(0.0, 1.0) : 0.0;
    unawaited(() async {
      try {
        // Incognito has to be honoured HERE: this writes straight to the
        // row, past the notifier's guard, and where you stopped reading is
        // exactly the trace incognito promises not to keep.
        if (await AppSettingsService(db).getIncognitoMode()) return;
        await (db.update(db.chapters)..where((t) => t.id.equals(chapterId)))
            .write(ChaptersCompanion(scrollPosition: Value(clamped)));
      } catch (_) {
        // A lost resume position must never be able to fail a teardown.
      }
    }());
  }

  bool _anchorUpdateScheduled = false;

  /// Refreshes [_lastAnchor] once the frame a scroll caused has laid out.
  ///
  /// Not in the scroll listener itself: it fires the moment the offset
  /// changes, BEFORE the list lays out the new frame, so the list's
  /// "which items are on screen" still described the previous one and the
  /// saved place lagged a jump behind — six paragraphs, in the test that
  /// caught it.
  void _scheduleAnchorUpdate() {
    if (_anchorUpdateScheduled) return;
    _anchorUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _anchorUpdateScheduled = false;
      if (!mounted) return;
      _lastAnchor = _currentAnchor() ?? _lastAnchor;
    });
  }

  /// The paragraph at the top of the screen and how far into it — null
  /// before the list has laid out. Only true after layout; see
  /// [_scheduleAnchorUpdate].
  ReadingAnchor? _currentAnchor() {
    if (!_listController.isAttached || !_scrollController.hasClients) {
      return null;
    }
    final range = _listController.visibleRange;
    if (range == null) return null;
    final item = range.$1;
    // Where that item starts: the list's top padding plus every item above
    // it — the same sums the list lays itself out by. (The package keeps
    // its own "offset of item i" for tests only.)
    var start = _kReaderListTopPadding;
    for (var i = 0; i < item; i++) {
      start += _listController.extentForIndex(i).$1;
    }
    final (extent, _) = _listController.extentForIndex(item);
    final into = extent > 0
        ? ((_scrollController.position.pixels - start) / extent).clamp(0.0, 1.0)
        : 0.0;
    return (item: item, into: into);
  }

  /// Writes the precise place. It goes to its own table, which nothing
  /// watches, so it can be saved as often as the reader pauses.
  void _persistAnchor(ReadingAnchor anchor) {
    final db = _db;
    if (db == null) return;
    final chapterId = widget.chapterId;
    unawaited(() async {
      try {
        if (await AppSettingsService(db).getIncognitoMode()) return;
        await db
            .into(db.readingPositions)
            .insertOnConflictUpdate(
              ReadingPositionsCompanion.insert(
                chapterId: Value(chapterId),
                item: anchor.item,
                itemOffset: anchor.into,
              ),
            );
      } catch (_) {
        // A lost resume position must never be able to fail a teardown.
      }
    }());
  }

  /// Saves both forms of where the reader is: on leaving the chapter and
  /// when the app goes to the background, where the system may end it.
  /// Not once the chapter is read, and not before any real scroll — a
  /// chapter shorter than the screen, or one closed before it laid out,
  /// would otherwise overwrite a saved place with "the top".
  void _persistPlace() {
    if (_markedAsRead || !_sawScroll) return;
    _persistFraction(_lastFraction);
    final anchor = _lastAnchor;
    if (anchor != null) _persistAnchor(anchor);
  }

  /// Jumps to [anchor]. Paragraph heights near it are estimates until they
  /// lay out, and laying them out can move the target, so this repeats
  /// for a few frames until the place stops moving.
  void _restoreAnchor(ReadingAnchor anchor) {
    var attempts = 0;
    void step() {
      if (!mounted ||
          !_scrollController.hasClients ||
          !_listController.isAttached) {
        return;
      }
      final count = _listController.numberOfItems;
      if (count == 0) return;
      final item = anchor.item.clamp(0, count - 1);
      final (extent, _) = _listController.extentForIndex(item);
      final before = _scrollController.position.pixels;
      // The point `into` the item goes to the top of the screen.
      // `_restoring` keeps `_onScroll` from reading the jump as a huge
      // scroll down and hiding the bars on every resume.
      _restoring = true;
      try {
        _listController.jumpToItem(
          index: item,
          scrollController: _scrollController,
          alignment: 0,
          rect: Rect.fromLTWH(0, anchor.into * extent, 0, 0),
        );
      } finally {
        _restoring = false;
      }
      final moved = (_scrollController.position.pixels - before).abs() >= 1;
      if ((moved || attempts == 0) && attempts++ < 6) {
        WidgetsBinding.instance.addPostFrameCallback((_) => step());
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => step());
  }

  /// On first build with data, jump to the saved scroll fraction. Reads
  /// the fraction FRESH from the DB rather than the cached reader state:
  /// scroll saves write straight to the `chapters` row (see
  /// [_persistFraction]) and bypass the cached notifier, so
  /// `state.chapter.scrollPosition` can still be the pre-scroll value (0)
  /// when resuming a chapter that was opened earlier this session — which
  /// made "Continue" open from the top. The fresh read fixes that.
  void _restoreScrollIfNeeded() {
    if (_initialScrollRestored) return;
    _initialScrollRestored = true;
    final db = _db;
    if (db == null) return;
    unawaited(() async {
      // The paragraph first: it survives a change of font, width or
      // margins, and a chapter that grew since. The fraction is the
      // fallback, for places saved before there were paragraphs to save
      // and for ones restored from a backup.
      final anchorRow =
          await (db.select(db.readingPositions)
                ..where((t) => t.chapterId.equals(widget.chapterId))
                ..limit(1))
              .getSingleOrNull();
      if (!mounted) return;
      if (anchorRow != null) {
        _restoreAnchor((item: anchorRow.item, into: anchorRow.itemOffset));
        return;
      }
      final row =
          await (db.select(db.chapters)
                ..where((t) => t.id.equals(widget.chapterId))
                ..limit(1))
              .getSingleOrNull();
      final fraction = row?.scrollPosition ?? 0.0;
      if (!mounted || fraction <= 0) return;
      // A lazy ListView reports a maxScrollExtent that grows as more items
      // lay out, so the first post-frame value can be 0 / far too small.
      // Retry a few frames until it stabilises, then seed _lastScrollOffset
      // so the first real _onScroll delta isn't a huge jump that instantly
      // hides the chrome.
      var attempts = 0;
      double lastMax = -1;
      void tryRestore() {
        if (!mounted || !_scrollController.hasClients) return;
        final pos = _scrollController.position;
        final max = pos.maxScrollExtent;
        if (max <= 0 && attempts < 8) {
          attempts++;
          WidgetsBinding.instance.addPostFrameCallback((_) => tryRestore());
          return;
        }
        final target = (fraction * max).clamp(0.0, max);
        // Seed the delta baseline BEFORE jumping: `jumpTo` notifies
        // listeners synchronously, so `_onScroll` would otherwise see a
        // delta of (target - 0) — a huge "scrolled down" jump — and
        // instantly hide the top bar and prev/next dock on every resume.
        _lastScrollOffset = target;
        _scrollController.jumpTo(target);
        // If the extent is still growing, jump again next frame so we land
        // on the intended fraction of the FINAL extent (bounded retries).
        if (max != lastMax && attempts < 8) {
          lastMax = max;
          attempts++;
          WidgetsBinding.instance.addPostFrameCallback((_) => tryRestore());
        }
      }

      WidgetsBinding.instance.addPostFrameCallback((_) => tryRestore());
    }());
  }

  /// Inserts a `history_entries` row exactly once per mount — runs once
  /// chapter data is available, regardless of whether the user scrolls.
  void _recordHistoryIfNeeded() {
    if (_historyRecorded) return;
    _historyRecorded = true;
    _novelId ??= ref
        .read(readerProvider(widget.chapterId))
        .valueOrNull
        ?.novel
        .id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(readerProvider(widget.chapterId).notifier);
      notifier.recordOpen();
      // A chapter reopened from the in-memory cache carries the chapter
      // list from when it was first loaded; pick up any since.
      unawaited(notifier.reloadSiblings());
      unawaited(_queueAhead());
    });
  }

  /// Queues the next few chapters for download so reading stays ahead of
  /// the network.
  ///
  /// Opt-in (the setting defaults to 0) because it spends data and
  /// storage the user didn't explicitly ask to spend. Entirely
  /// best-effort: any failure here must never disturb the chapter the
  /// user is actually reading, so everything is swallowed.
  Future<void> _queueAhead() async {
    try {
      final ahead = await ref
          .read(appSettingsServiceProvider)
          .getDownloadAhead();
      if (ahead <= 0 || !mounted) return;

      final state = ref.read(readerProvider(widget.chapterId)).valueOrNull;
      if (state == null) return;
      final siblings = state.siblings;
      final index = siblings.indexWhere((c) => c.id == widget.chapterId);
      if (index < 0) return;

      // Only chapters AFTER this one, and only ones not already read —
      // queueing something the user has finished would waste the slot.
      // `enqueueMany` skips anything already queued/downloading/done, so
      // re-entering a chapter can't pile up duplicates.
      final next = siblings
          .skip(index + 1)
          .where((c) => !c.isRead)
          .take(ahead)
          .map((c) => c.id)
          .toList(growable: false);
      if (next.isEmpty) return;

      final service = await ref.read(downloadServiceProvider.future);
      await service.enqueueMany(next);
    } catch (e) {
      if (kDebugMode) debugPrint('[reader] download-ahead skipped: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Backgrounding the app stops the clock; returning restarts it.
    if (state == AppLifecycleState.resumed) {
      if (!_readingTime.isRunning) _readingTime.start();
      _noteActivity();
      // Android restores the system bars when the app comes back to the
      // foreground, so the mode has to be re-asserted or the reader
      // quietly loses full screen after any trip to another app.
      _applySystemBars();
      // The background update may have found new chapters meanwhile.
      unawaited(
        ref.read(readerProvider(widget.chapterId).notifier).reloadSiblings(),
      );
    } else {
      _readingTime.stop();
      // The system may end a backgrounded app without warning; dispose
      // would never run.
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden) {
        _persistPlace();
      }
    }
  }

  /// Persists the accumulated reading time. Fire-and-forget by design:
  /// this runs from dispose, where awaiting is not an option, and a lost
  /// statistic is not worth a single frame of jank.
  void _flushReadingTime() {
    final elapsed = _readingTime.elapsed;
    // Too short to be reading, or long enough that the reader was left
    // open on a desk — either way, counting it would make the statistic
    // meaningless rather than merely imprecise.
    if (elapsed < const Duration(seconds: 5)) return;
    if (elapsed > const Duration(hours: 4)) return;
    final db = _db;
    final novelId = _novelId;
    if (db == null || novelId == null) return;

    // Written through the captured DB handle, not the notifier — by
    // dispose the auto-disposing reader provider may already be gone.
    // Fire-and-forget: dispose cannot await, and a lost statistic is not
    // worth a frame of jank.
    unawaited(() async {
      try {
        // Incognito has to be honoured HERE too. The notifier's guards
        // are gone by now, and "how long you read" is exactly the kind
        // of trace incognito promises not to keep.
        if (await AppSettingsService(db).getIncognitoMode()) return;
        // Keyed on the CHAPTER, not the novel. The novel-wide form was
        // right only while history held one row per novel; now that it
        // holds one per chapter it would add this session's minutes to
        // every chapter of the novel at once. See `addReadingDuration`
        // for why it targets a single row.
        await addReadingDuration(db, widget.chapterId, elapsed);
      } catch (_) {
        // Statistics must never be able to fail a screen teardown.
      }
    }());
  }

  /// Applies the "delete read chapters" window once a chapter is
  /// finished. Off by default; see `DownloadService.pruneReadDownloads`
  /// for the guards. Best-effort — failing to reclaim space must never
  /// interrupt reading.
  Future<void> _pruneReadDownloads() async {
    try {
      final state = ref.read(readerProvider(widget.chapterId)).valueOrNull;
      if (state == null) return;
      final service = await ref.read(downloadServiceProvider.future);
      await service.pruneReadDownloads(
        novelId: state.novel.id,
        currentChapterId: widget.chapterId,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[reader] prune skipped: $e');
    }
  }

  Future<void> _refresh() async {
    await ref.read(readerProvider(widget.chapterId).notifier).refresh();
  }

  /// Opens this chapter's own URL in the in-app browser. Same action as
  /// on Novel Details / Source Detail, and it exists here for the same
  /// reason: some sources gate chapter text behind a free account, and
  /// cookies captured in the WebView persist to the shared jar for that
  /// host. On a saved session we refetch so the now-readable text
  /// replaces the login wall — unless the chapter is rendered from disk,
  /// where there is nothing to refetch.
  Future<void> _openInWebView(String chapterUrl) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final uri = Uri.tryParse(chapterUrl);
    if (uri == null || uri.host.isEmpty) {
      messenger?.showErrorToast(t.sourceWebViewUnavailable);
      return;
    }
    final saved = await openSiteWebView(context, uri);
    if (!mounted) return;
    if (saved == true) {
      messenger?.showInfoToast(t.sourceWebViewSignedIn);
      final rendered = ref.read(readerProvider(widget.chapterId)).valueOrNull;
      if (rendered != null && !rendered.fromDownload) await _refresh();
    }
  }

  /// Opens a link from the chapter text in the system browser — see
  /// [resolveChapterLink] for which links qualify.
  Future<void> _openLink(String href, String chapterUrl) async {
    final target = resolveChapterLink(href, chapterUrl);
    if (target == null) return;
    try {
      await launchUrl(target, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (kDebugMode) debugPrint('[reader] could not open $target: $e');
    }
  }

  void _setDesktopFullScreen(bool on) {
    final window = appWindow;
    if (window == null) return;
    try {
      window.isFullScreen = on;
    } catch (e) {
      if (kDebugMode) debugPrint('[reader] full screen unavailable: $e');
    }
  }

  void _toggleDesktopFullScreen() {
    if (!isDesktopPlatform) return;
    final next = !_desktopFullScreen;
    setState(() => _desktopFullScreen = next);
    _setDesktopFullScreen(next);
  }

  /// Esc leaves full screen first, the reader second — what every
  /// desktop reader and video player does.
  void _escape() {
    if (_desktopFullScreen) {
      _toggleDesktopFullScreen();
      return;
    }
    unawaited(Navigator.maybePop(context));
  }

  /// Scrolls by [viewports] screens (negative is up), animated so the eye
  /// can follow where the text went.
  void _scrollBy(double viewports) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final target = (pos.pixels + viewports * pos.viewportDimension).clamp(
      pos.minScrollExtent,
      pos.maxScrollExtent,
    );
    unawaited(
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _scrollToEdge({required bool end}) {
    if (!_scrollController.hasClients) return;
    if (!end) {
      _scrollController.jumpTo(_scrollController.position.minScrollExtent);
      return;
    }
    // A lazy list only learns its real length as the last paragraphs lay
    // out, so a jump to "the end" lands where the ESTIMATE ended — short
    // of it. Jump again after each layout until the end stops moving.
    var jumps = 0;
    void toEnd() {
      if (!mounted || !_scrollController.hasClients) return;
      final pos = _scrollController.position;
      if (jumps > 0 && pos.pixels >= pos.maxScrollExtent) return;
      if (jumps++ >= 8) return;
      _scrollController.jumpTo(pos.maxScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) => toEnd());
    }

    toEnd();
  }

  /// The reader's keyboard: Space / Page keys a screen at a time, arrows a
  /// few lines, Home / End to the ends, Left / Right for the previous and
  /// next chapter — swapped in a right-to-left novel, where the next
  /// chapter lies to the LEFT, as the next page of an Arabic book does —
  /// F11 full screen (desktop) and Esc to leave it or the reader.
  Map<ShortcutActivator, VoidCallback> _keyBindings({
    required TextDirection direction,
    required VoidCallback? onPrev,
    required VoidCallback? onNext,
  }) {
    final rtl = direction == TextDirection.rtl;
    final left = rtl ? onNext : onPrev;
    final right = rtl ? onPrev : onNext;
    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.space): () => _scrollBy(0.9),
      const SingleActivator(LogicalKeyboardKey.space, shift: true): () =>
          _scrollBy(-0.9),
      const SingleActivator(LogicalKeyboardKey.pageDown): () => _scrollBy(0.9),
      const SingleActivator(LogicalKeyboardKey.pageUp): () => _scrollBy(-0.9),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
          _scrollBy(0.15),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => _scrollBy(-0.15),
      const SingleActivator(LogicalKeyboardKey.home): () =>
          _scrollToEdge(end: false),
      const SingleActivator(LogicalKeyboardKey.end): () =>
          _scrollToEdge(end: true),
      const SingleActivator(LogicalKeyboardKey.arrowLeft): ?left,
      const SingleActivator(LogicalKeyboardKey.arrowRight): ?right,
      if (isDesktopPlatform)
        const SingleActivator(LogicalKeyboardKey.f11): _toggleDesktopFullScreen,
      const SingleActivator(LogicalKeyboardKey.escape): _escape,
    };
    // Any key the reader handles is someone reading.
    return {
      for (final e in bindings.entries)
        e.key: () {
          _noteActivity();
          e.value();
        },
    };
  }

  /// The chapter list, from a FRESH read of the novel's chapters — see
  /// `ReaderNotifier.reloadSiblings`.
  Future<void> _openChaptersList() async {
    await ref.read(readerProvider(widget.chapterId).notifier).reloadSiblings();
    if (!mounted) return;
    final state = ref.read(readerProvider(widget.chapterId)).valueOrNull;
    if (state == null) return;
    await showChaptersListSheet(
      context,
      novelTitle: state.novel.title,
      siblings: state.siblings,
      currentChapterId: state.chapter.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Capture the keepAlive DB singleton for scroll-save writes that may
    // outlive the auto-disposing reader notifier (debounce / dispose).
    _db ??= ref.read(databaseProvider);
    final t = AppLocalizations.of(context);
    final asyncState = ref.watch(readerProvider(widget.chapterId));
    // Default ON while the setting stream is still resolving — the
    // readout is the common case, and flickering it in a frame later
    // would be more noticeable than showing it immediately.
    final showProgress =
        ref.watch(readerShowProgressProvider).valueOrNull ?? true;

    // Broken plugin → persistent Disable-source banner (excludes
    // network + Cloudflare).
    maybeShowPluginErrorToast(asyncState);

    // Cache-aware: when refresh fails AND prior text exists, toast.
    // Two responsibilities folded into one listener:
    //
    //   1. Surface error → toast (with the `!next.isLoading` guard
    //      so the loading-from-error intermediate state doesn't double-
    //      fire).
    //   2. Reset `_initialScrollRestored` when a FRESH ReaderState
    //      arrives after the provider was invalidated mid-read (e.g.
    //      the user removed the download from another surface, which
    //      fires `ref.invalidate(readerProvider(id))` → Riverpod rebuilds
    //      the family member → ReaderScreen's State object survives but
    //      with stale latches). Without this reset, the scroll-restore
    //      runs only on the FIRST `_restoreScrollIfNeeded()` call, so
    //      after invalidation the chapter re-renders at offset 0 and
    //      the user's position is silently lost. Detected as the
    //      "no-value → has-value" transition (the new build completed).
    ref.listen<AsyncValue<ReaderState>>(readerProvider(widget.chapterId), (
      prev,
      next,
    ) {
      if (next.hasError &&
          next.valueOrNull != null &&
          !next.isLoading &&
          !isDisableablePluginError(next.error)) {
        ScaffoldMessenger.maybeOf(context)?.showErrorToast(
          connectionErrorMessage(context, next.error) ?? t.readerRefreshFailed,
          actionLabel: t.readerRetry,
          onAction: _refresh,
        );
      }
      if (prev != null &&
          prev.valueOrNull == null &&
          next.valueOrNull != null) {
        _initialScrollRestored = false;
        _layoutChecked = false;
      }
    });

    final cached = asyncState.valueOrNull;

    // LOADING wins over error when nothing is cached — same reason as
    // novel_details: tapping the inline ErrorState's Retry sets
    // `AsyncLoading.copyWithPrevious(AsyncError)` which still has
    // `hasError == true`, so the old order kept the error screen up
    // for the entire retry attempt and the user got no signal at all.
    if (cached == null) {
      if (asyncState.isLoading) {
        return Scaffold(appBar: AppBar(), body: const NetworkAwareLoader());
      }
      if (asyncState.hasError) {
        final cfUrl = cloudflareUrlFromError(asyncState.error);
        if (cfUrl != null) {
          return Scaffold(
            appBar: AppBar(),
            body: CloudflareErrorState(url: cfUrl, onSolved: _refresh),
          );
        }
        return Scaffold(
          appBar: AppBar(),
          body: ErrorState(
            message:
                connectionErrorMessage(context, asyncState.error) ??
                t.readerLoadFailed,
            details: asyncState.error.toString(),
            retryLabel: t.readerRetry,
            onRetry: _refresh,
          ),
        );
      }
      return Scaffold(appBar: AppBar(), body: const NetworkAwareLoader());
    }

    _restoreScrollIfNeeded();
    _recordHistoryIfNeeded();
    _checkLayoutOnce();

    final direction = textDirectionForLanguage(cached.novel.language);
    // Read-once snapshot set in initState — see field doc-comment.
    // `followApp` resolves to (null, null) so callers fall through
    // to the active app `ColorScheme`.
    final readerColors = resolveReaderColors(_readerPreset);
    final bg = readerColors.background;
    final fg = readerColors.text;
    final dockColors = readerDockColors(background: bg, text: fg);

    // Where the current chapter sits in the novel-wide list — drives
    // prev/next enablement + the "N / M" counter.
    final siblings = cached.siblings;
    final currentIndex = siblings.indexWhere((c) => c.id == cached.chapter.id);
    final prevId = currentIndex > 0 ? siblings[currentIndex - 1].id : null;
    final nextId = currentIndex >= 0 && currentIndex < siblings.length - 1
        ? siblings[currentIndex + 1].id
        : null;
    // pushReplacement (not `go`) so Novel Details stays underneath as a
    // back target — `go` wipes the whole nav stack. Shared by the dock and
    // the keyboard.
    final VoidCallback? onPrev = prevId == null
        ? null
        : () => context.pushReplacement('/reader/$prevId');
    final VoidCallback? onNext = nextId == null
        ? null
        : () => context.pushReplacement('/reader/$nextId');

    // Rendered from the downloaded file rather than the source? Then
    // there is nothing to refresh: `build()` prefers the saved file on
    // every open, so a refetch would show text that silently reverts the
    // next time the chapter is opened. Both the top-bar action and
    // pull-to-refresh are gated on this so the two cannot disagree.
    final isOffline = cached.fromDownload;

    final marginPx = _readerMargin.marginPx;
    // The column cap in characters, measured at the size the text is
    // actually drawn — the system text scale included. The margin is
    // padding inside it, so it narrows the text on every window size.
    final drawnSize = MediaQuery.textScalerOf(
      context,
    ).scale(_readerFontSize.toDouble());
    // The paragraphs list too: a refresh (pull, or signing in through
    // the web view) can swap a short notice for the real chapter under
    // the same chapter id.
    final glyphKey = (
      cached.chapter.id,
      cached.paragraphs,
      drawnSize,
      direction,
    );
    if (glyphKey != _glyphEmKey) {
      _glyphEmKey = glyphKey;
      _glyphEm = measureGlyphEm(
        paragraphs: cached.paragraphs,
        style: (Theme.of(context).textTheme.bodyLarge ?? const TextStyle())
            .copyWith(fontSize: drawnSize, letterSpacing: 0),
        direction: direction,
      );
    }
    final columnMaxWidth = _readerTextWidth.maxColumnWidth(
      fontSize: drawnSize,
      glyphEm: _glyphEm,
    );
    // ≥ 600 dp → desktop / tablet: floating dock anchored to the
    // bottom-trailing corner (BR in LTR, BL in RTL). Compact pill,
    // mouse-reachable. < 600 dp → mobile: full-width bottom bar in
    // the thumb zone.
    final isWide = MediaQuery.sizeOf(context).width >= kReaderWideWindow;

    return Directionality(
      textDirection: direction,
      child: CallbackShortcuts(
        bindings: _keyBindings(
          direction: direction,
          onPrev: onPrev,
          onNext: onNext,
        ),
        child: Focus(
          focusNode: _keyFocus,
          autofocus: true,
          // Any touch anywhere — a link, a button, the page — counts as
          // reading for the keep-awake timer. A Listener, not a gesture
          // detector: it sees the pointer without competing for it.
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _noteActivity(),
            child: Scaffold(
              backgroundColor: bg,
              // Auto-hiding top bar via a Column + `AnimatedSize`: when the chrome
              // hides, the bar collapses to ZERO height and the reading area below
              // reflows UP to fill it — instead of leaving the old fixed AppBar
              // slot blank. The outer SafeArea keeps the bar (and the reflowed
              // text) clear of the status bar under edge-to-edge.
              body: SafeArea(
                top: true,
                bottom: false,
                child: Column(
                  children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _chromeVisible
                          ? _ReaderTopBar(
                              bg: bg,
                              fg: fg,
                              chapterName: cached.chapter.name,
                              novelTitle: cached.novel.title,
                              novelId: cached.novel.id,
                              onRefresh: isOffline ? null : _refresh,
                              onOpenInWebView: () =>
                                  _openInWebView(cached.chapter.url),
                              bookmarked: cached.chapter.isBookmarked,
                              onToggleBookmark: () => ref
                                  .read(
                                    readerProvider(widget.chapterId).notifier,
                                  )
                                  .toggleBookmark(),
                              fullScreen: isDesktopPlatform
                                  ? _desktopFullScreen
                                  : null,
                              onToggleFullScreen: _toggleDesktopFullScreen,
                            )
                          : const SizedBox(width: double.infinity, height: 0),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          // Pad bottom so list content scrolls past the floating
                          // dock. Mobile pads more because the dock spans full
                          // width; desktop only needs a small buffer since the
                          // corner dock only covers the BR area.
                          //
                          // GestureDetector wraps the body so a single tap on the
                          // reading surface toggles the auto-hide chrome — gives
                          // the user a way back when bars hide on scroll-down.
                          Positioned.fill(
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () => _toggleChrome(),
                              child: Padding(
                                // Dock clearance is applied on the ListView's own
                                // padding below, so text scrolls BEHIND the floating
                                // dock instead of reserving a blank strip here.
                                padding: EdgeInsets.zero,
                                child: cached.paragraphs.isEmpty
                                    ? Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(
                                            AppSpacing.xl,
                                          ),
                                          child: Text(
                                            t.readerNoContent,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color:
                                                      fg?.withValues(
                                                        alpha: 0.7,
                                                      ) ??
                                                      Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                ),
                                          ),
                                        ),
                                      )
                                    : RefreshIndicator.adaptive(
                                        onRefresh: _refresh,
                                        // Same gate as the top-bar action: a
                                        // downloaded chapter renders from disk,
                                        // so the pull must not fire either.
                                        // Rejecting the notification disables
                                        // the gesture outright rather than
                                        // spinning on a no-op.
                                        notificationPredicate: (notification) =>
                                            !isOffline &&
                                            defaultScrollNotificationPredicate(
                                              notification,
                                            ),
                                        // Cap the reader column to a sensible book-
                                        // page width on desktop / tablets — line
                                        // lengths above ~75 chars hurt readability,
                                        // and without the cap the margin slider has
                                        // no visible effect on wide windows.
                                        // Scrollbar wraps the FULL-WIDTH area (forced LTR so
                                        // it sits on the RIGHT even for Arabic) → the thumb
                                        // sits at the WINDOW's right edge, not beside the
                                        // centered text column. The text is centered + width-
                                        // capped INSIDE, and each item is re-wrapped in the
                                        // reading `direction` so the Arabic still flows RTL.
                                        // (Scrollbar is interactive chrome, not content, so
                                        // per RTL design guidance we don't mirror it.)
                                        child: Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: ScrollConfiguration(
                                            // Suppress the always-on desktop scrollbar; we
                                            // render our own tied to the reader chrome so it
                                            // shows while the bars are up and hides when the
                                            // user taps into distraction-free reading (or
                                            // scrolls down). Mobile keeps its transient one.
                                            behavior: ScrollConfiguration.of(
                                              context,
                                            ).copyWith(scrollbars: false),
                                            child: Scrollbar(
                                              controller: _scrollController,
                                              thumbVisibility:
                                                  isDesktopPlatform &&
                                                  _chromeVisible,
                                              // Cap the reader column on wide windows to the
                                              // chosen line length (`ReaderTextWidth`, in
                                              // characters — a fixed 720 px used to strand the
                                              // text in the middle of a desktop window with no
                                              // way to widen it). The scrollbar above stays at
                                              // the window edge regardless.
                                              child: Center(
                                                child: ConstrainedBox(
                                                  constraints: BoxConstraints(
                                                    maxWidth: columnMaxWidth,
                                                  ),
                                                  // SuperListView, not
                                                  // ListView: it can say
                                                  // which paragraph is at
                                                  // the top and jump back
                                                  // to one, which resume
                                                  // needs.
                                                  child: SuperListView.builder(
                                                    listController:
                                                        _listController,
                                                    controller:
                                                        _scrollController,
                                                    padding: EdgeInsets.only(
                                                      left: marginPx,
                                                      right: marginPx,
                                                      top:
                                                          _kReaderListTopPadding,
                                                      // Clear the floating dock (its
                                                      // footprint + system inset) so
                                                      // the last paragraph and the
                                                      // 95 %-read region aren't stuck
                                                      // behind it.
                                                      //
                                                      // In full screen the system
                                                      // inset collapses to zero, and
                                                      // the text then runs into the
                                                      // strip a swipe-up owns — the
                                                      // gesture bar normally, and in
                                                      // immersive mode the gesture
                                                      // that brings the bars back.
                                                      // Android's edge-to-edge
                                                      // guidance is explicit that
                                                      // swipeable regions want
                                                      // `systemGestures()` insets and
                                                      // that READABLE content gets
                                                      // protected while decorative
                                                      // content may bleed; a novel is
                                                      // the readable case. So take
                                                      // whichever inset is larger.
                                                      bottom:
                                                          AppSpacing.lg +
                                                          (isWide ? 24 : 88) +
                                                          _bottomSafeStrip(
                                                            context,
                                                          ),
                                                    ),
                                                    itemCount:
                                                        cached.blocks.length +
                                                        1,
                                                    itemBuilder: (ctx, i) {
                                                      final Widget item = i == 0
                                                          ? _ChapterTitleBlock(
                                                              novelTitle: cached
                                                                  .novel
                                                                  .title,
                                                              chapterName:
                                                                  cached
                                                                      .chapter
                                                                      .name,
                                                              overrideTextColor:
                                                                  fg,
                                                              bodyFontSize:
                                                                  _readerFontSize
                                                                      .toDouble(),
                                                            )
                                                          : _blockWidget(
                                                              cached.blocks[i -
                                                                  1],
                                                              overrideTextColor:
                                                                  fg,
                                                              fontSize:
                                                                  _readerFontSize
                                                                      .toDouble(),
                                                              lineHeight:
                                                                  _readerLineHeight,
                                                              textAlign:
                                                                  _readerTextAlign,
                                                              paragraphSpacingEm:
                                                                  _readerParagraphSpacing,
                                                              imageBaseUrl:
                                                                  cached
                                                                      .chapter
                                                                      .url,
                                                              sourceId: cached
                                                                  .novel
                                                                  .sourceId,
                                                              novelUrl: cached
                                                                  .novel
                                                                  .url,
                                                              novelTitle: cached
                                                                  .novel
                                                                  .title,
                                                              hideHarakat:
                                                                  _hideHarakat,
                                                              onLinkTap:
                                                                  (
                                                                    href,
                                                                  ) => _openLink(
                                                                    href,
                                                                    cached
                                                                        .chapter
                                                                        .url,
                                                                  ),
                                                            );
                                                      // Reading direction restored per item so
                                                      // the scrollbar (LTR) stays right while
                                                      // the text flows RTL.
                                                      return Directionality(
                                                        textDirection:
                                                            direction,
                                                        child: item,
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          // Time + battery, only where the system's own bar that
                          // shows them has gone: the reader's chrome is hidden
                          // AND the system bars went with it (Android full
                          // screen) or the desktop window is full screen.
                          if (_showClockBattery &&
                              !_chromeVisible &&
                              ((immersiveModeSupported && _immersive) ||
                                  _desktopFullScreen))
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: _bottomSafeStrip(context) + AppSpacing.xs,
                              child: Center(
                                child: ReaderStatusLine(
                                  textColor: fg,
                                  backgroundColor: bg,
                                ),
                              ),
                            ),
                          // Desktop / tablet → compact corner-anchored dock
                          // (BR in LTR, BL in RTL via Positioned.directional).
                          // Mobile → full-width centred bottom bar.
                          Positioned.directional(
                            textDirection: direction,
                            start: isWide ? null : 0,
                            end: isWide ? AppSpacing.lg : 0,
                            bottom: 0,
                            child: SafeArea(
                              top: false,
                              child: AnimatedSlide(
                                offset: _chromeVisible
                                    ? Offset.zero
                                    : const Offset(0, 1.5),
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                                child: Padding(
                                  padding: isWide
                                      ? const EdgeInsets.only(
                                          bottom: AppSpacing.lg,
                                        )
                                      : const EdgeInsets.fromLTRB(
                                          AppSpacing.lg,
                                          0,
                                          AppSpacing.lg,
                                          AppSpacing.md,
                                        ),
                                  child: ReaderBottomBar(
                                    compact: isWide,
                                    currentIndex: currentIndex < 0
                                        ? 0
                                        : currentIndex,
                                    total: siblings.length,
                                    onPrev: onPrev,
                                    onNext: onNext,
                                    onChaptersList: _openChaptersList,
                                    onSettings: _openSettingsSheet,
                                    progressPercent: showProgress
                                        ? _progressPercent
                                        : null,
                                    foregroundColor: fg,
                                    // Fill and border come from the SAME
                                    // palette as the text. Passing only the
                                    // foreground left these on the app theme.
                                    surfaceColor: dockColors.surface,
                                    borderColor: dockColors.border,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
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

  void _openSettingsSheet() {
    final svc = ref.read(appSettingsServiceProvider);
    showReaderSettingsSheet(
      context,
      bundle: ReaderSettingsBundle(
        preset: _readerPreset,
        fontSize: _readerFontSize,
        lineHeight: _readerLineHeight,
        paragraphSpacing: _readerParagraphSpacing,
        textAlign: _readerTextAlign,
        margin: _readerMargin,
        textWidth: _readerTextWidth,
        immersive: _immersive,
        keepScreenOn: _keepScreenOn,
        hideHarakat: _hideHarakat,
        showClockBattery: _showClockBattery,
        // Read live rather than from a mirrored field: this one is also
        // reachable from the app's own Settings screen, so a snapshot
        // taken at mount could be stale by the time the sheet opens.
        showProgress: ref.read(readerShowProgressProvider).valueOrNull ?? true,
        showImages: ref.read(readerShowImagesProvider).valueOrNull ?? true,
        onPresetChanged: (v) {
          svc.setReaderThemePreset(v);
          setState(() => _readerPreset = v);
        },
        // A change that moves the text keeps the reader's place by itself:
        // SuperListView holds the visible paragraph steady when paragraphs
        // above it change height (a plain ListView kept the scroll OFFSET,
        // and the text slid out from under the reader).
        onFontSizeChanged: (v) {
          svc.setReaderFontSize(v);
          setState(() => _readerFontSize = v);
        },
        onLineHeightChanged: (v) {
          svc.setReaderLineHeight(v);
          setState(() => _readerLineHeight = v);
        },
        onParagraphSpacingChanged: (v) {
          svc.setReaderParagraphSpacing(v);
          setState(() => _readerParagraphSpacing = v);
        },
        onTextAlignChanged: (v) {
          svc.setReaderTextAlign(v);
          setState(() => _readerTextAlign = v);
        },
        onImmersiveChanged: (v) {
          svc.setReaderImmersive(v);
          setState(() => _immersive = v);
          // Applied immediately, which in practice only ever means
          // turning it OFF: the sheet opens from the dock, so the chrome
          // is visible while it is up and `_immersive && !_chromeVisible`
          // is false. Switching it on takes effect on the next tap.
          _applySystemBars();
        },
        onKeepScreenOnChanged: (v) {
          svc.setReaderKeepScreenOn(v);
          setState(() => _setKeepScreenOn(v));
        },
        onShowProgressChanged: svc.setReaderShowProgress,
        onShowImagesChanged: svc.setReaderShowImages,
        onHideHarakatChanged: (v) {
          svc.setReaderHideHarakat(v);
          setState(() => _hideHarakat = v);
        },
        onShowClockBatteryChanged: (v) {
          svc.setReaderShowClockBattery(v);
          setState(() => _showClockBattery = v);
        },
        onMarginChanged: (v) {
          svc.setReaderMargin(v);
          setState(() => _readerMargin = v);
        },
        onTextWidthChanged: (v) {
          svc.setReaderTextWidth(v);
          setState(() => _readerTextWidth = v);
        },
      ),
    );
  }
}

/// The reader's top bar (back + chapter name + jump-to-novel). Built as a
/// plain fixed-height toolbar — NOT a `Scaffold.appBar` — so it can sit in a
/// Column and collapse to zero height via `AnimatedSize` when the chrome
/// hides, letting the reading text reflow up into its place. Colours track
/// the active reader preset (`bg` / `fg`).
class _ReaderTopBar extends StatelessWidget {
  const _ReaderTopBar({
    required this.bg,
    required this.fg,
    required this.chapterName,
    required this.novelTitle,
    required this.novelId,
    required this.onRefresh,
    required this.onOpenInWebView,
    required this.bookmarked,
    required this.onToggleBookmark,
    required this.fullScreen,
    required this.onToggleFullScreen,
  });

  final Color? bg;
  final Color? fg;
  final String chapterName;
  final String novelTitle;
  final int novelId;

  /// Null when the chapter is rendered from its downloaded file, which
  /// disables the action — see the `isOffline` note at the call site.
  final VoidCallback? onRefresh;
  final VoidCallback onOpenInWebView;

  /// The chapter's bookmark, toggled from the page it marks.
  final bool bookmarked;
  final VoidCallback onToggleBookmark;

  /// Desktop window full screen; null hides the button (mobile has the
  /// system-bars setting instead).
  final bool? fullScreen;
  final VoidCallback onToggleFullScreen;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    // A phone keeps Bookmark beside the title and folds the rarer
    // actions into a menu: four icons left the chapter title a few
    // letters wide on a 360 dp screen. Wider windows keep every icon.
    // (UI/UX batch 2, decision 8 — Mihon's reader bar does the same.)
    final compact = MediaQuery.sizeOf(context).width < kReaderWideWindow;
    void openNovel() => context.push('/novel/$novelId');

    return Material(
      color: bg,
      child: ConstrainedBox(
        // At least a toolbar tall, and free to grow: two lines at 2x
        // text need more than 56.
        constraints: const BoxConstraints(minHeight: kToolbarHeight),
        child: Row(
          children: [
            // Same widget the AppBar used internally — pops via
            // `Navigator.maybePop` and mirrors correctly under RTL.
            BackButton(color: fg),
            // Chapter first (what the user is reading), novel below. The
            // pair opens the novel's page.
            Expanded(
              child: Semantics(
                button: true,
                onTapHint: t.readerOpenNovel,
                child: InkWell(
                  onTap: openNovel,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                      horizontal: AppSpacing.xs,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chapterName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium?.copyWith(
                            color: fg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          novelTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: (fg ?? text.bodySmall?.color)?.withValues(
                              alpha: 0.72,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                bookmarked ? Icons.bookmark : Icons.bookmark_border_outlined,
              ),
              color: fg,
              tooltip: bookmarked
                  ? t.chapterActionUnbookmark
                  : t.chapterActionBookmark,
              onPressed: onToggleBookmark,
            ),
            if (fullScreen != null)
              IconButton(
                icon: Icon(
                  fullScreen! ? Icons.fullscreen_exit : Icons.fullscreen,
                ),
                color: fg,
                tooltip: '${t.readerSettingsImmersive} (F11)',
                onPressed: onToggleFullScreen,
              ),
            if (compact)
              PopupMenuButton<_ReaderBarAction>(
                icon: Icon(Icons.more_vert, color: fg),
                tooltip: t.readerMoreActions,
                onSelected: (action) => switch (action) {
                  _ReaderBarAction.refresh => onRefresh?.call(),
                  _ReaderBarAction.webView => onOpenInWebView(),
                  _ReaderBarAction.novel => openNovel(),
                },
                itemBuilder: (_) => [
                  // Disabled — not hidden — while the chapter is read
                  // from its download, and it says why.
                  PopupMenuItem(
                    value: _ReaderBarAction.refresh,
                    enabled: onRefresh != null,
                    child: MenuItemRow(
                      icon: Icons.refresh,
                      label: onRefresh == null
                          ? t.readerRefreshUnavailableOffline
                          : t.readerRefresh,
                    ),
                  ),
                  PopupMenuItem(
                    value: _ReaderBarAction.webView,
                    child: MenuItemRow(
                      icon: Icons.public,
                      label: t.sourceWebViewOpen,
                    ),
                  ),
                  PopupMenuItem(
                    value: _ReaderBarAction.novel,
                    child: MenuItemRow(
                      icon: Icons.home_outlined,
                      label: t.readerOpenNovel,
                    ),
                  ),
                ],
              )
            else ...[
              // Refetch this chapter from its source. Disabled — not
              // hidden — while the chapter is downloaded, so the action
              // stays where the user expects it and the tooltip can say
              // why it is unavailable.
              IconButton(
                icon: const Icon(Icons.refresh),
                color: fg,
                disabledColor: fg?.withValues(alpha: 0.38),
                tooltip: onRefresh == null
                    ? t.readerRefreshUnavailableOffline
                    : t.readerRefresh,
                onPressed: onRefresh,
              ),
              // Open the chapter's own page in the in-app browser
              // (sign-in walls, Cloudflare checks, or reading it there).
              IconButton(
                icon: const Icon(Icons.public),
                color: fg,
                tooltip: t.sourceWebViewOpen,
                onPressed: onOpenInWebView,
              ),
              // Jump to this chapter's novel page (its TOC) — handy when
              // the Reader was opened from History / Updates. Pushes to
              // keep the back stack intact.
              IconButton(
                icon: const Icon(Icons.home_outlined),
                color: fg,
                tooltip: t.readerOpenNovel,
                onPressed: openNovel,
              ),
            ],
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

enum _ReaderBarAction { refresh, webView, novel }

/// Centered title block at the top of the chapter — novel name (small),
/// chapter name (1.5× body, centered), and an ornamental divider.
class _ChapterTitleBlock extends StatelessWidget {
  const _ChapterTitleBlock({
    required this.novelTitle,
    required this.chapterName,
    required this.bodyFontSize,
    this.overrideTextColor,
  });

  final String novelTitle;
  final String chapterName;

  /// The reader's text size. The title follows it: at the theme's fixed
  /// title size it sat smaller than the body for anyone reading large.
  final double bodyFontSize;

  /// When non-null, applied to all three text rows so reader presets
  /// (Sepia / AMOLED / etc) read on top of the preset bg.
  final Color? overrideTextColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Muted helpers when no override. `onSurfaceVariant`, not `outline`:
    // outline is a border colour and fails text contrast (1.22:1).
    final mutedColor =
        overrideTextColor?.withValues(alpha: 0.55) ?? scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            novelTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: mutedColor,
              fontSize: bodyFontSize * 0.7,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            chapterName,
            textAlign: TextAlign.center,
            // 1.25 × the body: 22.5 sp at the default 18, about where the
            // fixed title sat, and it stays the larger of the two.
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: overrideTextColor,
              fontSize: bodyFontSize * 1.25,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: Text(
              '── ✦ ──',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: mutedColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// One paragraph of body text. `textAlign: TextAlign.start` — never
/// hard-code `left`/`right` so RTL flows correctly. `letterSpacing: 0`
/// avoids breaking Arabic ligatures.
/// One chapter block as a widget.
///
/// A `switch` on a sealed type, not a sniff. The first version asked
/// `tokens.length == 1 && tokens.single.isImage` — an invariant only the
/// parser upheld, with a silent fall-through to `Text.rich` (where an
/// image contributed nothing and vanished again) if it ever stopped
/// holding. Here the compiler will not let a new block type be
/// forgotten.
Widget _blockWidget(
  ChapterBlock block, {
  required Color? overrideTextColor,
  required double fontSize,
  required double lineHeight,
  required ReaderTextAlign textAlign,
  required double paragraphSpacingEm,
  required String? imageBaseUrl,
  required String sourceId,
  required String novelUrl,
  required String novelTitle,
  required bool hideHarakat,
  required ValueChanged<String> onLinkTap,
}) => switch (block) {
  TextBlock(:final tokens) => _ReaderParagraph(
    tokens: tokens,
    overrideTextColor: overrideTextColor,
    fontSize: fontSize,
    lineHeight: lineHeight,
    textAlign: textAlign,
    paragraphSpacingEm: paragraphSpacingEm,
    hideHarakat: hideHarakat,
    onLinkTap: onLinkTap,
  ),
  ImageBlock() => Padding(
    padding: EdgeInsets.only(bottom: paragraphSpacingEm * fontSize),
    child: _ChapterImage(
      block: block,
      baseUrl: imageBaseUrl,
      sourceId: sourceId,
      novelUrl: novelUrl,
      novelTitle: novelTitle,
      textColor: overrideTextColor,
      fontSize: fontSize,
    ),
  ),
};

/// Max decode width for an in-chapter image, in physical pixels.
const int _kChapterImageDecodeWidth = 1440;

/// A picture the author put in the middle of the prose.
///
/// Not `novels.isManga` — that is for chapters which ARE images. This
/// is a novel that occasionally carries a map or an illustration, and
/// the two want opposite defaults.
class _ChapterImage extends ConsumerStatefulWidget {
  const _ChapterImage({
    required this.block,
    required this.baseUrl,
    required this.sourceId,
    required this.novelUrl,
    required this.novelTitle,
    required this.textColor,
    required this.fontSize,
  });

  final ImageBlock block;
  final String? baseUrl;

  /// Identifies the novel's folder, so a downloaded picture can be found
  /// beside its chapters. Built with the same `novelFolderName` the
  /// downloader used, so the two cannot point at different directories.
  final String sourceId;
  final String novelUrl;
  final String novelTitle;
  final Color? textColor;
  final double fontSize;

  @override
  ConsumerState<_ChapterImage> createState() => _ChapterImageState();
}

class _ChapterImageState extends ConsumerState<_ChapterImage> {
  /// Set when the reader taps "Show this image" on the placeholder.
  ///
  /// Deliberately per-widget and not persisted: the setting stays off,
  /// and this reveals ONE picture. Someone reading on mobile data wants
  /// to see the map in this chapter, not to opt back into every
  /// illustration in the novel.
  bool _revealed = false;

  ImageBlock get block => widget.block;
  String? get baseUrl => widget.baseUrl;
  String get sourceId => widget.sourceId;
  String get novelUrl => widget.novelUrl;
  String get novelTitle => widget.novelTitle;
  Color? get textColor => widget.textColor;
  double get fontSize => widget.fontSize;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final show =
        (ref.watch(readerShowImagesProvider).valueOrNull ?? true) || _revealed;
    final resolved = _absolute(block.url, baseUrl);

    // Turned off, unusable, or pointing somewhere we refuse to fetch —
    // all three land on the same marker rather than on nothing. An image
    // silently missing is indistinguishable from a chapter that lost its
    // text, which is the failure this whole change exists to end.
    final blocked = resolved == null || !isSafePluginUrl(resolved);
    if (!show || blocked) {
      return _Placeholder(
        label: block.alt?.isNotEmpty == true ? block.alt! : t.readerImageHidden,
        textColor: textColor,
        fontSize: fontSize,
        // Offered only when the image is merely HIDDEN. A blocked one has
        // nowhere to load from, and a button that cannot work is worse
        // than no button.
        actionLabel: blocked ? null : t.readerImageShowThis,
        onAction: blocked ? null : () => setState(() => _revealed = true),
      );
    }

    // LOCAL FIRST. A downloaded chapter saves its pictures beside itself,
    // and reading offline is the whole reason they are on disk — going to
    // the network first would defeat it, and `CachedNetworkImage`'s own
    // cache is app-private and dies with a Clear Data.
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: _LocalOrNetworkImage(
        url: resolved,
        sourceId: sourceId,
        novelUrl: novelUrl,
        novelTitle: novelTitle,
        pending: (context) => _Placeholder(
          label: block.alt?.isNotEmpty == true
              ? block.alt!
              : t.readerImageLoading,
          textColor: textColor,
          fontSize: fontSize,
        ),
        fallback: (context) => GuardedNetworkImage(
          url: resolved,
          // Full width, natural height: an illustration in prose is a
          // figure, not a thumbnail.
          width: double.infinity,
          fit: BoxFit.fitWidth,
          // CAPPED, like every other CachedNetworkImage in this app.
          //
          // A decoded bitmap is 4 bytes per pixel however small the
          // compressed file is, so a source serving a 20000x20000 image
          // allocates gigabytes and OOM-kills the app — a lesson this
          // repo already learned and wrote down in
          // `lib/widgets/image_preview.dart`. These URLs come from
          // plugin-scraped pages, which is exactly the untrusted case.
          // 1440 px covers a full-width figure on any phone.
          memCacheWidth: _kChapterImageDecodeWidth,
          placeholder: (_, _) => _Placeholder(
            label: block.alt?.isNotEmpty == true
                ? block.alt!
                : t.readerImageLoading,
            textColor: textColor,
            fontSize: fontSize,
          ),
          errorWidget: (_, _, _) => _Placeholder(
            label: block.alt?.isNotEmpty == true
                ? block.alt!
                : t.readerImageFailed,
            textColor: textColor,
            fontSize: fontSize,
          ),
        ),
      ),
    );
  }

  /// Resolves a possibly-relative `src` against the chapter's URL.
  static String? _absolute(String src, String? base) {
    final raw = src.trim();
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    // A `data:` image is already self-contained, but CachedNetworkImage
    // cannot fetch one — treat it as unusable rather than showing a
    // broken box.
    if (raw.startsWith('data:')) return null;
    if (base == null) return null;
    try {
      return Uri.parse(base).resolve(raw).toString();
    } catch (_) {
      return null;
    }
  }
}

/// Draws the copy saved beside the chapter when there is one, and only
/// then falls back to the network.
///
/// Local first, deliberately: a downloaded chapter's pictures are on disk
/// precisely so the chapter reads offline, and asking the network first
/// would defeat that. `CachedNetworkImage`'s own cache is not a
/// substitute — it lives in app-private storage and dies with a Clear
/// Data, whereas these sit in the folder the user chose.
///
/// Bytes rather than `Image.file`, because on Android the storage folder
/// is a SAF tree: there is no filesystem path to open, only a document
/// URI the store reads through. The same code then works on both
/// backends instead of desktop-only.
class _LocalOrNetworkImage extends ConsumerStatefulWidget {
  const _LocalOrNetworkImage({
    required this.url,
    required this.sourceId,
    required this.novelUrl,
    required this.novelTitle,
    required this.fallback,
    required this.pending,
  });

  final String url;
  final String sourceId;
  final String novelUrl;
  final String novelTitle;
  final WidgetBuilder fallback;

  /// Drawn while the local lookup is still running.
  ///
  /// NOT the network tier: starting a download before knowing whether a
  /// saved copy exists means the image can lay out three times — marker,
  /// then network, then local — and every one of those changes the list's
  /// extent under the reader's thumb.
  final WidgetBuilder pending;

  @override
  ConsumerState<_LocalOrNetworkImage> createState() =>
      _LocalOrNetworkImageState();
}

class _LocalOrNetworkImageState extends ConsumerState<_LocalOrNetworkImage> {
  late final List<String> _segments = chapterImageSegments(
    sourceId: widget.sourceId,
    novelUrl: widget.novelUrl,
    novelTitle: widget.novelTitle,
    imageUrl: widget.url,
  );

  late final String _key = _segments.join('/');

  /// Null until resolved. Set synchronously from the cache when this
  /// image has been seen before, so a scroll back does not flicker
  /// through the placeholder again.
  Future<MemoryImage?>? _pending;

  @override
  void initState() {
    super.initState();
    if (!chapterImageCache.contains(_key)) _pending = _read();
  }

  Future<MemoryImage?> _read() async {
    try {
      final store = await ref.read(chapterStoreProvider.future);
      if (!store.isReady) return _remember(null);
      final bytes = await store.readAuxFile(_segments);
      if (bytes == null || bytes.isEmpty) return _remember(null);
      return _remember(MemoryImage(Uint8List.fromList(bytes)));
    } catch (_) {
      // No folder chosen, no permission, nothing saved — all mean the
      // same thing here: use the network.
      return _remember(null);
    }
  }

  /// Resolved images go through [chapterImageCache] — see there for why it
  /// exists and why it is bounded.
  MemoryImage? _remember(MemoryImage? image) {
    if (image == null) {
      chapterImageCache.putMiss(_key);
    } else {
      chapterImageCache.putHit(_key, image);
    }
    return image;
  }

  Widget _draw(BuildContext context, MemoryImage? image) {
    if (image == null) {
      // Nothing saved — the network tier draws its own placeholder.
      return widget.fallback(context);
    }
    return Image(
      image: ResizeImage(
        image,
        // Capped like every other decode in this app: a decoded bitmap is
        // 4 bytes per pixel however small the file is, and these bytes
        // came from a source-supplied URL.
        width: _kChapterImageDecodeWidth,
        policy: ResizeImagePolicy.fit,
      ),
      width: double.infinity,
      fit: BoxFit.fitWidth,
      // Already decoded and cached by Flutter — no fade, or every scroll
      // back would flash.
      gaplessPlayback: true,
      errorBuilder: (context, _, _) => widget.fallback(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Seen before: draw immediately, no placeholder, no store round trip.
    if (chapterImageCache.contains(_key)) {
      return _draw(context, chapterImageCache[_key]);
    }
    // Not known — or known at initState and gone since: the cache is
    // bounded, and misses are cleared when a chapter opens. Without this
    // the FutureBuilder below would wait on a null future and show the
    // placeholder for good.
    _pending ??= _read();
    return FutureBuilder<MemoryImage?>(
      future: _pending,
      builder: (context, snap) => snap.connectionState == ConnectionState.done
          ? _draw(context, snap.data)
          : widget.pending(context),
    );
  }
}

/// Stands in for an image that is off, loading, or unavailable.
///
/// Deliberately a visible marker and not an empty box: the bug being
/// fixed here is a picture vanishing with no trace, and "hidden by a
/// setting" must not look the same as "the chapter is broken".
class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.label,
    required this.textColor,
    required this.fontSize,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final Color? textColor;
  final double fontSize;

  /// Optional affordance rendered under the label. Used by the
  /// hidden-image placeholder to fetch just that one picture without
  /// turning the setting back on.
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = textColor ?? scheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: ink.withValues(alpha: 0.28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_outlined, size: fontSize * 1.1, color: ink),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ink.withValues(alpha: 0.85),
                    fontSize: fontSize * 0.82,
                  ),
                ),
              ),
            ],
          ),
          if (onAction != null && actionLabel != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton.icon(
              onPressed: onAction,
              icon: Icon(Icons.download_outlined, size: fontSize * 0.95),
              label: Text(
                actionLabel!,
                style: TextStyle(fontSize: fontSize * 0.82),
              ),
              style: TextButton.styleFrom(
                foregroundColor: ink,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                minimumSize: const Size(0, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReaderParagraph extends StatefulWidget {
  const _ReaderParagraph({
    required this.tokens,
    this.overrideTextColor,
    this.fontSize = 18,
    this.lineHeight = 1.7,
    this.textAlign = ReaderTextAlign.start,
    this.paragraphSpacingEm = 0.7,
    this.hideHarakat = false,
    this.onLinkTap,
  });

  /// The paragraph as styled runs. A plugin that sends plain text
  /// arrives here as a single unstyled run, so the common case renders
  /// exactly as it did before rich text existed.
  final RichParagraph tokens;

  /// When non-null, applied as the body-text colour so reader presets
  /// (Sepia / AMOLED / etc) read on top of the preset bg.
  final Color? overrideTextColor;

  /// Reader typography — fed live from the settings sheet. Defaults
  /// match the Arabic defaults.
  final double fontSize;
  final double lineHeight;
  final ReaderTextAlign textAlign;

  /// Vertical space between paragraphs in em (× current font size).
  final double paragraphSpacingEm;

  /// Draw the text without Arabic harakat (see `stripHarakat`).
  final bool hideHarakat;

  /// Opens a link's target. Links were underlined and did nothing.
  final ValueChanged<String>? onLinkTap;

  @override
  State<_ReaderParagraph> createState() => _ReaderParagraphState();
}

class _ReaderParagraphState extends State<_ReaderParagraph> {
  /// One recognizer per link run, made once per paragraph and disposed
  /// with it — a recognizer built in `build` would leak on every repaint
  /// of the chapter (a slider drag rebuilds every paragraph).
  late List<TapGestureRecognizer?> _recognizers = _makeRecognizers();

  List<TapGestureRecognizer?> _makeRecognizers() => [
    for (final t in widget.tokens)
      t.href == null
          ? null
          : (TapGestureRecognizer()
              // `widget` read at tap time, so a rebuilt paragraph uses the
              // current callback rather than the first one.
              ..onTap = () => widget.onLinkTap?.call(t.href!)),
  ];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r?.dispose();
    }
  }

  @override
  void didUpdateWidget(_ReaderParagraph old) {
    super.didUpdateWidget(old);
    if (!identical(old.tokens, widget.tokens)) {
      _disposeRecognizers();
      _recognizers = _makeRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  /// Styling for one run, layered on top of the paragraph's base style.
  ///
  /// Links are underlined but NOT recoloured: an accent-coloured link in
  /// the middle of a chapter fights the reader themes (sepia, AMOLED)
  /// and pulls the eye out of the prose. Underline alone is enough to
  /// mark it.
  TextStyle _styleFor(InlineToken t, TextStyle? base) {
    final decorations = <TextDecoration>[
      if (t.underline || t.href != null) TextDecoration.underline,
      if (t.strike) TextDecoration.lineThrough,
    ];
    return (base ?? const TextStyle()).copyWith(
      fontWeight: t.bold ? FontWeight.w700 : null,
      fontStyle: t.italic ? FontStyle.italic : null,
      decoration: decorations.isEmpty
          ? null
          : TextDecoration.combine(decorations),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final tokens = w.tokens;
    final base = Theme.of(context).textTheme.bodyLarge?.copyWith(
      fontSize: w.fontSize,
      height: w.lineHeight,
      letterSpacing: 0,
      color: w.overrideTextColor,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: w.paragraphSpacingEm * w.fontSize),
      child: Text.rich(
        TextSpan(
          children: [
            for (var i = 0; i < tokens.length; i++)
              TextSpan(
                text: w.hideHarakat
                    ? stripHarakat(tokens[i].text)
                    : tokens[i].text,
                // A plain run gets NO style override at all, so the
                // inherited body style applies untouched — the styled
                // path can't change how ordinary prose renders.
                style: tokens[i].isPlain ? null : _styleFor(tokens[i], base),
                recognizer: _recognizers[i],
              ),
          ],
        ),
        // Per paragraph, not per novel: an all-Latin "[Level Up!]" line in
        // an Arabic novel runs left-to-right, and the reverse.
        textDirection: paragraphDirection(
          tokens.map((t) => t.text).join(),
          Directionality.of(context),
        ),
        textAlign: w.textAlign == ReaderTextAlign.justify
            ? TextAlign.justify
            : TextAlign.start,
        style: base,
      ),
    );
  }
}
