// Reader screen — Phase 3 MVP.
//
// Full-screen route (outside the shell, per ARCHITECTURE.md §16.5) at
// `/reader/:chapterId`. Reached by tapping a chapter row on Novel
// Details. Resolves direction from `novel.language` and wraps the whole
// scaffold in `Directionality` so the AppBar back-arrow + scroll
// physics flip on RTL languages too (§7).
//
// MVP scope (this iteration):
//   - Chapter title block + paragraphs in a vertical scroll
//   - Top AppBar with back arrow + chapter name (auto-hide deferred)
//   - Marks chapter as read once scroll passes 95 % (§19.2)
//   - Persists scroll fraction on dispose so reopen restores position
//   - Cache-aware error UX (inline ErrorState on first load, snackbar
//     when prior text is on screen)
//
// Polish deferred to later Reader iterations (§17.6, §19.5, §19.6):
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
//     which is fine for typical chapter sizes; revisit at the §11 perf
//     pass in Phase 6.5)

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/error_state.dart';
import '../data/reader_notifier.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.chapterId});

  final int chapterId;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final _scrollController = ScrollController();
  Timer? _saveDebounce;
  bool _markedAsRead = false;
  bool _initialScrollRestored = false;
  bool _historyRecorded = false;

  /// Snapshot of the reader theme preset, read once at mount via a
  /// post-frame callback.  We deliberately do NOT `ref.watch` the
  /// `readerThemePresetProvider` Stream — subscribing keeps the
  /// Drift stream alive across the whole reader lifecycle, which
  /// makes `pumpAndSettle` hang in widget tests (no stable point).
  /// UX trade-off: changing the preset while a chapter is open
  /// doesn't repaint live; users re-enter the Reader to see it
  /// applied. Acceptable since the preset is set in Settings.
  ReaderThemePreset _readerPreset = ReaderThemePreset.followApp;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final preset = await ref
          .read(appSettingsServiceProvider)
          .getReaderThemePreset();
      if (!mounted || preset == _readerPreset) return;
      setState(() => _readerPreset = preset);
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    // Best-effort scroll save on pop. The debounced save may not have
    // fired yet if the user scrolls + immediately pops.
    _flushScrollSave();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// Schedules a 2-second-debounced scroll-position save and triggers
  /// `markAsRead` once we've passed 95 % of the chapter (§19.2).
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) return;

    final fraction = pos.pixels / pos.maxScrollExtent;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      ref
          .read(readerProvider(widget.chapterId).notifier)
          .saveScrollFraction(fraction);
    });

    if (!_markedAsRead && fraction >= 0.95) {
      _markedAsRead = true;
      ref.read(readerProvider(widget.chapterId).notifier).markAsRead();
    }
  }

  void _flushScrollSave() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) return;
    final fraction = pos.pixels / pos.maxScrollExtent;
    // Don't await — dispose can't be async, and Drift accepts the
    // pending write.
    unawaited(
      ref
          .read(readerProvider(widget.chapterId).notifier)
          .saveScrollFraction(fraction),
    );
  }

  /// On first build with data, jump to the saved scroll fraction. We
  /// schedule via post-frame so the ScrollController is attached.
  void _restoreScrollIfNeeded(double fraction) {
    if (_initialScrollRestored || fraction <= 0) return;
    _initialScrollRestored = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final pos = _scrollController.position;
      if (pos.maxScrollExtent <= 0) return;
      _scrollController.jumpTo(fraction * pos.maxScrollExtent);
    });
  }

  /// Inserts a `history_entries` row exactly once per mount — runs once
  /// chapter data is available, regardless of whether the user scrolls.
  void _recordHistoryIfNeeded() {
    if (_historyRecorded) return;
    _historyRecorded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(readerProvider(widget.chapterId).notifier).recordOpen();
    });
  }

  Future<void> _refresh() async {
    await ref.read(readerProvider(widget.chapterId).notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncState = ref.watch(readerProvider(widget.chapterId));

    // Cache-aware: when refresh fails AND prior text exists, snackbar.
    ref.listen<AsyncValue<ReaderState>>(readerProvider(widget.chapterId), (
      prev,
      next,
    ) {
      if (next.hasError && next.valueOrNull != null) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(t.readerRefreshFailed),
            action: SnackBarAction(label: t.readerRetry, onPressed: _refresh),
          ),
        );
      }
    });

    final cached = asyncState.valueOrNull;

    if (asyncState.hasError && cached == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorState(
          message: t.readerLoadFailed,
          details: asyncState.error.toString(),
          retryLabel: t.readerRetry,
          onRetry: _refresh,
        ),
      );
    }

    if (cached == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: AdaptiveProgressIndicator()),
      );
    }

    _restoreScrollIfNeeded(cached.chapter.scrollPosition);
    _recordHistoryIfNeeded();

    final direction = textDirectionForLanguage(cached.novel.language);
    // Read-once snapshot set in initState — see field doc-comment.
    // `followApp` resolves to (null, null) so callers fall through
    // to the active app `ColorScheme`.
    final readerColors = resolveReaderColors(_readerPreset);
    final bg = readerColors.background;
    final fg = readerColors.text;

    return Directionality(
      textDirection: direction,
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          // Match the AppBar to the reader bg so the chrome blends
          // instead of fighting the preset.
          backgroundColor: bg,
          foregroundColor: fg,
          title: Text(
            cached.chapter.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: cached.paragraphs.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Text(
                    t.readerNoContent,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color:
                          fg?.withValues(alpha: 0.7) ??
                          Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.lg,
                  ),
                  // +1 for the title block sliver header.
                  itemCount: cached.paragraphs.length + 1,
                  itemBuilder: (ctx, i) {
                    if (i == 0) {
                      return _ChapterTitleBlock(
                        novelTitle: cached.novel.title,
                        chapterName: cached.chapter.name,
                        overrideTextColor: fg,
                      );
                    }
                    return _ReaderParagraph(
                      text: cached.paragraphs[i - 1],
                      overrideTextColor: fg,
                    );
                  },
                ),
              ),
      ),
    );
  }
}

/// Centered title block at the top of the chapter — novel name (small),
/// chapter name (1.5× body, centered), and an ornamental divider per
/// ARCHITECTURE.md §19.1.
class _ChapterTitleBlock extends StatelessWidget {
  const _ChapterTitleBlock({
    required this.novelTitle,
    required this.chapterName,
    this.overrideTextColor,
  });

  final String novelTitle;
  final String chapterName;

  /// When non-null, applied to all three text rows so reader presets
  /// (Sepia / AMOLED / etc) read on top of the preset bg.
  final Color? overrideTextColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Muted helpers when no override — preserve the existing M3 look.
    final mutedColor =
        overrideTextColor?.withValues(alpha: 0.55) ?? scheme.outline;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            novelTitle,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: mutedColor),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            chapterName,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: overrideTextColor),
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
/// avoids breaking Arabic ligatures (§7).
class _ReaderParagraph extends StatelessWidget {
  const _ReaderParagraph({required this.text, this.overrideTextColor});

  final String text;

  /// When non-null, applied as the body-text colour so reader presets
  /// (Sepia / AMOLED / etc) read on top of the preset bg.
  final Color? overrideTextColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Text(
        text,
        textAlign: TextAlign.start,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          height: 1.7,
          letterSpacing: 0,
          color: overrideTextColor,
        ),
      ),
    );
  }
}
