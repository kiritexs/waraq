// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// App-wide key/value settings service.
//
// Persists arbitrary string values against the `app_settings` Drift
// table. Typed wrappers (`AppThemeMode` etc.)
// live alongside the raw `get`/`set`/`watch` so callers don't have to
// re-implement enum<->string serialization at every site.
//
// Performance note: theme/font lookups happen on every rebuild, so
// they're served from a Riverpod `StreamProvider` wrapping a Drift
// stream — the value cache is implicit (Drift dedups identical
// emissions, Riverpod dedups identical AsyncValues).

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:material_ui/material_ui.dart' show Color, Locale, ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../database/database.dart';
import '../database/database_provider.dart';
import '../network/user_agent.dart';
import '../security/app_lock_service.dart';
import 'nav_preferences.dart';
import 'update_preferences.dart';
import '../theme/app_color_theme.dart';
import '../theme/theme_tokens.dart';

/// User-selectable app theme mode, mapped to a `ThemeMode` by
/// [resolveThemeMode]. The colours are a separate setting,
/// `AppThemeChoice` (theme + pure black).
///
/// Pure black used to be a fourth mode, stored as `amoled`; it now reads
/// as [dark] here and as the pure-black switch there.
enum AppThemeMode {
  light,
  dark,
  system;

  static AppThemeMode fromKey(String? raw) {
    return switch (raw) {
      'light' => AppThemeMode.light,
      // Pure black was a mode before the dark styles; still dark.
      'dark' || 'amoled' => AppThemeMode.dark,
      _ => AppThemeMode.system,
    };
  }

  String get key => name;
}

/// Library card layout — grid is the dense visual mode, list is the
/// information-dense row mode.
enum LibraryViewMode {
  grid,
  list;

  static LibraryViewMode fromKey(String? raw) {
    return switch (raw) {
      'list' => LibraryViewMode.list,
      _ => LibraryViewMode.grid,
    };
  }

  String get key => name;
}

/// Library "read status" filter — independent of sort.
///   - `all`: no filter.
///   - `hasUnread`: only show novels with at least one unread chapter.
///   - `allRead`: only show novels where every chapter is read.
enum LibraryReadFilter {
  all,
  hasUnread,
  allRead;

  static LibraryReadFilter fromKey(String? raw) {
    return switch (raw) {
      'hasUnread' => LibraryReadFilter.hasUnread,
      'allRead' => LibraryReadFilter.allRead,
      _ => LibraryReadFilter.all,
    };
  }

  String get key => name;
}

/// Library sort order. Default `title` matches
/// the current MVP behaviour; `dateAdded` and `lastRead` will land in
/// follow-up iterations as those columns get reliable values.
enum LibrarySort {
  title,
  dateAdded,
  lastRead;

  static LibrarySort fromKey(String? raw) {
    return switch (raw) {
      'dateAdded' => LibrarySort.dateAdded,
      'lastRead' => LibrarySort.lastRead,
      _ => LibrarySort.title,
    };
  }

  String get key => name;
}

/// Reader text alignment. `start` flows naturally with RTL
/// (Arabic right-aligns automatically). `justify` evens both edges —
/// looks classic in Latin scripts but breaks Arabic without kashida.
enum ReaderTextAlign {
  start,
  justify;

  static ReaderTextAlign fromKey(String? raw) {
    return switch (raw) {
      'justify' => ReaderTextAlign.justify,
      _ => ReaderTextAlign.start,
    };
  }

  String get key => name;
}

/// Reader horizontal margin preset. The screen translates
/// `narrow` / `normal` / `wide` into pixel padding around the body
/// column (see `marginPx` getter).
enum ReaderMargin {
  narrow,
  normal,
  wide;

  static ReaderMargin fromKey(String? raw) {
    return switch (raw) {
      'narrow' => ReaderMargin.narrow,
      'wide' => ReaderMargin.wide,
      _ => ReaderMargin.normal,
    };
  }

  String get key => name;

  /// Horizontal padding in logical pixels applied around the reader
  /// body column. Wider spread than the original 12/24/40 so the
  /// difference reads on both phone and desktop. On a wide window the
  /// column itself is capped by [ReaderTextWidth], so the margin acts
  /// against that column rather than the whole window.
  double get marginPx => switch (this) {
    ReaderMargin.narrow => 8,
    ReaderMargin.normal => 28,
    ReaderMargin.wide => 64,
  };
}

/// How wide the reading column may grow on a wide window, in characters
/// per line.
///
/// The column used to be a fixed 720 px, centred, with nothing to change
/// it: on a maximised desktop window the chapter sat in a strip in the
/// middle of the screen. The cap itself is right — a full 1920 px line is
/// ~190 characters at 18 sp, three times the 45–75 that reads well, which
/// is why desktop readers (Kindle, Calibre, Readest) keep a column and let
/// you size it. So it is sized, not removed.
///
/// Counted in CHARACTERS, not pixels, so the line length stays put when
/// the font grows; a pixel cap held fewer and fewer characters as the
/// text got bigger. Only a phone-narrow window is never wide enough for
/// any of these to apply.
enum ReaderTextWidth {
  narrow,
  normal,
  wide,
  full;

  static ReaderTextWidth fromKey(String? raw) {
    return switch (raw) {
      'narrow' => ReaderTextWidth.narrow,
      'wide' => ReaderTextWidth.wide,
      'full' => ReaderTextWidth.full,
      _ => ReaderTextWidth.normal,
    };
  }

  String get key => name;

  /// Characters per line, or null for the whole window.
  int? get charsPerLine => switch (this) {
    ReaderTextWidth.narrow => 55,
    ReaderTextWidth.normal => 70,
    ReaderTextWidth.wide => 95,
    ReaderTextWidth.full => null,
  };

  /// The widest the reading column may be. The chosen [ReaderMargin] is
  /// padding INSIDE it.
  ///
  /// [fontSize] is the size the text is actually drawn at — after the
  /// system text scale — so "70 characters" means 70 of the glyphs on
  /// screen. [glyphEm] is how wide one of them is, as a fraction of the
  /// font size: the reader measures it from the chapter's own text in its
  /// own font (Arabic runs narrower than Latin, so a fixed half-em gave
  /// Arabic chapters ~95 characters on a "70" line); half an em is the
  /// fallback estimate.
  ///
  /// The column allows for the NORMAL margin, whatever margin is chosen,
  /// so the line holds about [charsPerLine] characters at the default
  /// margin and the margin setting then visibly narrows or widens it.
  /// Sizing it with the chosen margin instead cancelled the margin out:
  /// on any window wider than the column, a bigger margin just made the
  /// centred column bigger and the text stayed exactly where it was.
  /// At 18 sp `normal` comes to 686 px — where the old fixed 720 px cap
  /// sat.
  double maxColumnWidth({
    required double fontSize,
    double glyphEm = kReaderGlyphEm,
  }) {
    final chars = charsPerLine;
    if (chars == null) return double.infinity;
    return chars * fontSize * glyphEm + 2 * ReaderMargin.normal.marginPx;
  }
}

/// The average advance of a body-text glyph, as a fraction of the font
/// size. See [ReaderTextWidth.maxColumnWidth].
const double kReaderGlyphEm = 0.5;

/// Reader-screen theme preset — INDEPENDENT of the app chrome theme.
/// A user can read in Sepia while the rest of the app sits in Dark,
/// or vice versa.
///
///   - `followApp` → use the active app theme's `colorScheme` (the
///     reader inherits whatever the chrome looks like).  Default.
///   - `light` / `sepia` / `dark` / `amoled` → pin specific bg/text
///     colours from [AppReaderPalette] regardless of the app theme.
enum ReaderThemePreset {
  followApp,
  light,
  sepia,
  dark,
  amoled;

  static ReaderThemePreset fromKey(String? raw) {
    return switch (raw) {
      'light' => ReaderThemePreset.light,
      'sepia' => ReaderThemePreset.sepia,
      'dark' => ReaderThemePreset.dark,
      'amoled' => ReaderThemePreset.amoled,
      _ => ReaderThemePreset.followApp,
    };
  }

  String get key => name;
}

/// A filter that can require a property, forbid it, or ignore it.
///
/// Boolean filters ("downloaded") only ever answer half a question:
/// they can show you what IS downloaded but never what ISN'T, which is
/// the more useful query when you are about to go offline. Mihon uses
/// this shape for every one of its boolean library filters and it is
/// strictly more expressive at no extra UI cost — one chip, three taps.
enum TriState {
  /// Filter is off; the property is not considered at all.
  ignored,

  /// Only novels WITH the property.
  included,

  /// Only novels WITHOUT the property.
  excluded;

  static TriState fromKey(String? raw) => switch (raw) {
    'included' => TriState.included,
    'excluded' => TriState.excluded,
    _ => TriState.ignored,
  };

  String get key => name;

  /// Cycle order for a single tap target: off → require → forbid → off.
  TriState get next => switch (this) {
    TriState.ignored => TriState.included,
    TriState.included => TriState.excluded,
    TriState.excluded => TriState.ignored,
  };

  /// Applies this filter to whether a novel HAS the property.
  bool matches(bool hasProperty) => switch (this) {
    TriState.ignored => true,
    TriState.included => hasProperty,
    TriState.excluded => !hasProperty,
  };
}

/// How often to reconcile the download table against the folder on disk.
///
/// Exists because the chapters live somewhere the USER controls: they
/// can add files (a restored backup, a copy from another device) or
/// delete them from a file manager, and the app only finds out by
/// looking. The cost of looking is a directory walk — cheap on desktop,
/// a binder round-trip per novel folder on Android's SAF — so how often
/// is worth leaving to the person whose library it is.
enum DownloadCheckFrequency {
  /// Only the manual "Find downloaded chapters" action.
  never,
  everyLaunch,
  hourly,
  daily;

  static DownloadCheckFrequency fromKey(String? raw) => switch (raw) {
    'never' => DownloadCheckFrequency.never,
    'everyLaunch' => DownloadCheckFrequency.everyLaunch,
    'daily' => DownloadCheckFrequency.daily,
    _ => DownloadCheckFrequency.hourly,
  };

  String get key => name;

  /// Minimum gap between automatic checks. Null means "never run
  /// automatically"; zero means "every launch, no throttle".
  Duration? get interval => switch (this) {
    DownloadCheckFrequency.never => null,
    DownloadCheckFrequency.everyLaunch => Duration.zero,
    DownloadCheckFrequency.hourly => const Duration(hours: 1),
    DownloadCheckFrequency.daily => const Duration(days: 1),
  };
}

/// Setting key constants
class AppSettingKeys {
  AppSettingKeys._();

  /// Stored as `AppThemeMode.key` (`light` / `dark` / `system`); older
  /// builds also wrote `amoled`, which reads as `dark` + pure black.
  static const String themeMode = 'app_theme_mode';

  /// Stored as `AppColorTheme.key`. Unset → indigo, or what an older
  /// [legacyDarkStyle] row says.
  static const String colorTheme = 'app_color_theme';

  /// `true` / `false`. Unset → on only if an older build stored pure black
  /// ([legacyDarkStyle] `black`, or [themeMode] `amoled`).
  static const String pureBlack = 'app_pure_black';

  /// A short-lived dark-only picker (warm / graphite / midnight / black);
  /// read, never written.
  static const String legacyDarkStyle = 'app_dark_style';

  /// Boolean — `"true"` shows 18+ plugins in Sources / Extensions /
  /// Available; anything else (including absence) hides them. Default
  /// OFF. Stored as `"true"` / `"false"` so
  /// the same `app_settings` text column serves every type.
  static const String showNsfwSources = 'show_nsfw_sources';

  /// BCP-47 locale tag — `"en"`, `"ar"`, etc. Absent or empty → follow
  /// the system locale (`MaterialApp.locale = null`). Restricted at
  /// the UI layer to whatever's in `AppLocalizations.supportedLocales`.
  static const String locale = 'app_locale';

  /// One of `ReaderThemePreset.key` (`followApp` / `light` / `sepia` /
  /// `dark` / `amoled`). Independent of the app theme.
  /// Default `followApp`.
  static const String readerThemePreset = 'reader_theme_preset';

  /// Reader paragraph font size in logical pixels. Clamped 12–28 at
  /// the UI layer. Default 18.
  static const String readerFontSize = 'reader_font_size';

  /// Reader paragraph `TextStyle.height` (line-height multiplier).
  /// Stored as a fixed-point string ('1.7') because the
  /// `app_settings` table only holds text. Clamped 1.4–2.2 at the UI
  /// layer. Default 1.7 (matches the Arabic default).
  static const String readerLineHeight = 'reader_line_height';

  /// Reader text alignment — `ReaderTextAlign.key` (`start` / `justify`).
  /// Default `start` ("Arabic looks broken without kashida").
  static const String readerTextAlign = 'reader_text_align';

  /// Reader horizontal margin — `ReaderMargin.key` (`narrow` / `normal`
  /// / `wide`). Default `normal`. The screen converts this to a
  /// concrete pixel padding (`ReaderMargin.marginPx`: 8 / 28 / 64).
  static const String readerMargin = 'reader_margin';

  /// Reader column width on wide windows — `ReaderTextWidth.key`
  /// (`narrow` / `normal` / `wide` / `full`). Default `normal`.
  static const String readerTextWidth = 'reader_text_width';

  /// Paragraph spacing in em — clamped 0.4–1.5, default 0.7.
  /// Stored as a fixed-point string ('0.7').
  static const String readerParagraphSpacing = 'reader_paragraph_spacing';

  /// Library card layout — `LibraryViewMode.key` (`grid` / `list`).
  /// Default `grid`.
  static const String libraryViewMode = 'library_view_mode';

  /// Library sort order — `LibrarySort.key` (`title` / `dateAdded`
  /// / `lastRead`). Default `title`.
  static const String librarySort = 'library_sort';

  /// `LibraryReadFilter.key`. Default `all`.
  static const String libraryReadFilter = 'library_read_filter';

  /// CSV of BCP-47 language tags the user wants to see (empty → all).
  /// e.g. `"en,ar"` or `""`.
  static const String libraryLanguageFilter = 'library_language_filter';

  /// Languages the Browse › Extensions tab shows. Empty = every
  /// language, which is the default: a filter that hides things by
  /// default is a bug report waiting to happen.
  static const String extensionLanguageFilter = 'extension_language_filter';

  /// CSV of plugin ids the user wants to see (empty → all).
  static const String libraryPluginFilter = 'library_plugin_filter';
  static const String libraryStatusFilter = 'library_status_filter';

  /// Last-selected category id on Library (int as string, "-1" or
  /// empty → All).
  static const String libraryCategoryId = 'library_category_id';

  /// Timestamp of the most recent library-wide refresh
  /// (`LibraryRefreshService.refreshAll`). ISO-8601 string. Drives the
  /// AppBar subtitle on the Updates tab ("Refreshed 3m ago").
  static const String updatesLastRefreshedAt = 'updates_last_refreshed_at';

  /// Timestamp of the refresh *before* the current one — captured by
  /// shifting `updatesLastRefreshedAt` into this slot on each
  /// `stampRefreshNow()`. Used to mark chapters as "NEW" when their
  /// `dateUpload` is later than this watermark.
  static const String updatesPreviousRefreshedAt =
      'updates_previous_refreshed_at';

  /// When the user last looked at the Updates tab (ISO-8601) — entering or
  /// leaving it. The nav badge counts updates that arrived after this, as
  /// Mihon's "unseen updates" count does. Device-local: it is about what
  /// was seen on THIS device.
  static const String updatesSeenAt = 'updates_seen_at';

  /// Custom HTTP User-Agent for all source/plugin traffic. Empty/absent →
  /// the built-in [defaultUserAgent]. Mihon-style "Advanced" knob: lets a
  /// user paste their real browser's UA when a source's anti-bot is picky.
  static const String userAgent = 'network_user_agent';

  /// How many DIFFERENT sources may download at once. Raising this
  /// widens how many sites are worked in parallel; how hard any ONE
  /// site is hit is [parallelChapterLimit]. Clamped 1–5, default 3.
  static const String parallelSourceLimit = 'download_parallel_source_limit';

  /// How many chapters may download at once FROM THE SAME source.
  ///
  /// This used to be hard-wired to 1, which is why "download 200
  /// chapters of one novel" was fully serial: a chapter's HTTP request
  /// happens INSIDE the plugin's JS call, so the source's single runtime
  /// was held for the whole round-trip and the next chapter could not
  /// start until it landed. Queue depth made no difference — the work
  /// was network-bound and the network was single-file.
  ///
  /// Clamped 1–3, default 3. The ceiling is not arbitrary: it matches
  /// `kMaxRuntimesPerPlugin` in the plugin worker, and asking for more
  /// than there are runtimes just re-serializes inside the worker. Set
  /// it to 1 for a source that rate-limits or throws Cloudflare
  /// challenges under concurrency.
  static const String parallelChapterLimit = 'download_parallel_chapter_limit';

  /// Boolean — keep the screen awake while reading. Default ON: a screen
  /// that dims and locks mid-page is the commoner complaint by far.
  ///
  /// It used to default OFF because a wakelock nobody asked for drains
  /// the battery — true of one held for as long as the reader is open, a
  /// phone face-up on a table with a chapter showing. So it is no longer
  /// that: the reader holds the screen awake only while it is being read
  /// and lets go after `kReaderAwakeIdle` without a touch, scroll or key,
  /// from where the system's own timeout takes over.
  static const String readerKeepScreenOn = 'reader_keep_screen_on';

  /// Boolean — hide the SYSTEM status and navigation bars along with the
  /// app's own chrome while reading. Default ON, matching Mihon.
  ///
  /// Without it, tapping to hide the reader's bars gave back the app's
  /// top bar and dock but left Android's status and navigation bars on
  /// screen, so "distraction-free" still spent two strips of a phone
  /// screen on a clock and three buttons.
  static const String readerImmersive = 'reader_immersive';

  /// Boolean — show a "42%" progress readout in the reader's bottom
  /// bar. Default ON: it's the cheapest possible answer to "how much of
  /// this chapter is left", and it costs no space we weren't using.
  static const String readerShowProgress = 'reader_show_progress';

  /// Boolean — in full screen, show the time and battery level at the
  /// foot of the page (the system bar that carries them is hidden then).
  /// Default ON; it only ever appears in full screen.
  static const String readerShowClockBattery = 'reader_show_clock_battery';

  /// Boolean — draw Arabic text without its harakat (the short-vowel
  /// marks: fatha, damma, kasra, tanween, shadda, sukun, dagger alif).
  /// Default OFF: they are the author's text. Some readers find fully
  /// vocalised prose slow going, and some translations scatter them
  /// unevenly. Stripped at render time only: the saved chapter keeps
  /// them, and turning this off brings them straight back.
  static const String readerHideHarakat = 'reader_hide_harakat';

  /// Whether a picture inside a chapter is drawn while reading.
  ///
  /// Deliberately about DISPLAY only. Saving images alongside a
  /// downloaded chapter is a separate question — data now versus
  /// storage forever — and it needs the downloaded-chapter format to be
  /// able to reference a file, which it cannot yet. That switch arrives
  /// with the capability, not before it: a setting that gates nothing
  /// is worse than no setting.
  static const String readerShowImages = 'reader_show_images';

  /// Whether a chapter's images are saved beside it when downloaded.
  ///
  /// Separate from [readerShowImages] because they cost different things:
  /// data now versus storage forever. Someone may well want illustrations
  /// on screen without adding them to a four-hundred-chapter offline
  /// download, and one switch would force a choice neither answer needs.
  static const String downloadChapterImages = 'downloads_chapter_images';

  /// Boolean — when ON, reading a chapter records NO history entry and
  /// does not advance read state. Default OFF.
  static const String incognitoMode = 'incognito_mode';

  /// Boolean — when ON, the library hides anything with no downloaded
  /// chapters and source fetches are refused rather than attempted.
  /// Default OFF. This is the offline / metered-connection mode.
  static const String downloadedOnlyMode = 'downloaded_only_mode';

  /// How many chapters ahead of the one being read to queue for
  /// download. 0 (default) disables it — automatic downloading is opt-in
  /// because it spends the user's data and storage without them asking.
  /// Clamped 0–10.
  static const String downloadAhead = 'download_ahead';

  /// Sliding window of READ chapters whose downloads are kept.
  ///
  ///   -1 (default) — never delete anything automatically
  ///    0           — delete a chapter's download as soon as it's read
  ///    N           — keep the last N read chapters, delete older ones
  ///
  /// Default is -1 because this deletes files the user chose to
  /// download; silently reclaiming them is not a decision to make on
  /// someone's behalf.
  static const String keepReadChapters = 'downloads_keep_read_chapters';

  /// `AppLockMode.key`. Default `never` — a lock nobody asked for is an
  /// obstacle, not a feature.
  static const String appLockMode = 'security_app_lock_mode';

  /// Boolean — Android `FLAG_SECURE`. Default OFF.
  static const String secureScreen = 'security_secure_screen';

  /// `DownloadCheckFrequency.key`. Default `hourly` — matches the TTL
  /// Mihon puts on its download cache.
  static const String downloadsAutoCheck = 'downloads_auto_check';

  /// ISO-8601 timestamp of the last automatic download reindex.
  /// Throttles the startup sweep — see `reindexIfStale`.
  static const String downloadsLastReindexAt = 'downloads_last_reindex_at';

  /// Boolean — hide results already in the library from Browse and
  /// global search. Default OFF; the in-library badge already marks
  /// them, and hiding by default would make a source look emptier than
  /// it is.
  static const String hideInLibraryResults = 'browse_hide_in_library';

  /// Boolean — global search lists only the sources that found something
  /// (Mihon's "Has results" chip). Default OFF.
  static const String globalSearchOnlyWithResults =
      'global_search_only_results';

  /// JSON object of `sourceId -> ISO-8601 timestamp` for sources whose
  /// every library novel failed on the last refresh. Sources that
  /// answered are removed from the map rather than stamped with a
  /// success time — absence means healthy, which keeps the map small
  /// and makes "is it broken" a single lookup.
  static const String failingSources = 'sources_failing';

  /// `NavStyle.key` — the bottom nav's container shape.
  static const String navStyle = 'nav_style';

  /// `NavLabels.key` — which destinations show their name.
  static const String navLabels = 'nav_labels';

  /// Whether the Updates / History destinations appear in the nav. The
  /// ROUTES always exist — hiding a tab must not make a screen
  /// unreachable, so More grows a row for whichever is hidden.
  static const String navShowUpdatesTab = 'nav_tab_updates';
  static const String navShowHistoryTab = 'nav_tab_history';

  /// `AutoUpdateInterval.key`.
  static const String autoUpdateInterval = 'auto_update_interval';
  static const String autoUpdateWifiOnly = 'auto_update_wifi_only';
  static const String autoUpdateChargingOnly = 'auto_update_charging_only';

  /// App updates (a new version of Waraq itself, not new chapters):
  /// whether Waraq looks for one by itself, when it last did (ms since the
  /// epoch), and a version the person chose to skip.
  static const String appUpdateAutoCheck = 'app_update_auto_check';
  static const String appUpdateLastCheck = 'app_update_last_check';
  static const String appUpdateSkipped = 'app_update_skipped';

  /// `SmartUpdateRule.encode` — which novels a library update skips.
  static const String librarySmartUpdate = 'library_update_smart_rules';

  /// `CategoryScope.encode` — which categories a library update covers.
  /// Device-local (holds category row ids; see backup_service).
  static const String libraryUpdateCategories = 'library_update_categories';

  /// Boolean — queue new chapters for download after an update.
  static const String downloadNewChapters = 'download_new_chapters';

  /// `CategoryScope.encode` — which categories [downloadNewChapters]
  /// applies to. Device-local, like [libraryUpdateCategories].
  static const String downloadNewCategories = 'download_new_categories';

  /// The running update's lease (see `update_lease.dart`). Runtime
  /// state, never a preference.
  static const String libraryUpdateLease = 'library_update_lease';

  /// The last update's failures (see `update_error_log.dart`).
  static const String libraryUpdateErrors = 'library_update_errors';

  /// The novels whose failures the user has already seen and dismissed,
  /// so the same dead sources stop raising the Updates banner.
  static const String libraryUpdateErrorsDismissed =
      'library_update_errors_dismissed';

  /// Per-category notification opt-outs, independent of the OS grant.
  static const String notifyNewChapters = 'notify_new_chapters';
  static const String notifyDownloads = 'notify_downloads';

  /// Tri-state library filters — `TriState.key`, default `ignored`.
  static const String libraryDownloadedFilter = 'library_downloaded_filter';
  static const String libraryStartedFilter = 'library_started_filter';
  static const String libraryBookmarkedFilter = 'library_bookmarked_filter';

  /// Boolean — unread-count badge on library covers. Default ON.
  static const String libraryUnreadBadge = 'library_unread_badge';

  /// Boolean — downloaded-count badge on library covers. Default OFF,
  /// so a fresh install isn't covered in zeroes.
  static const String libraryDownloadBadge = 'library_download_badge';
}

class AppSettingsService {
  AppSettingsService(this._db);

  final AppDatabase _db;

  /// One-shot read. Returns `null` if the key has never been written.
  Future<String?> get(String key) async {
    final row =
        await (_db.select(_db.appSettings)
              ..where((t) => t.key.equals(key))
              ..limit(1))
            .getSingleOrNull();
    return row?.value;
  }

  /// Upsert — same row PK is `key`, so re-writing updates the value.
  Future<void> set(String key, String value) async {
    await _db
        .into(_db.appSettings)
        .insert(
          AppSettingsCompanion.insert(key: key, value: value),
          onConflict: DoUpdate(
            (_) => AppSettingsCompanion(value: Value(value)),
            target: [_db.appSettings.key],
          ),
        );
  }

  /// Drift stream of a single key. Emits whenever any write to the
  /// `app_settings` table affects this row (Drift dedups by content).
  /// Use this to power a `StreamProvider` so widgets rebuild when the
  /// user flips a toggle elsewhere in the app.
  Stream<String?> watch(String key) {
    final query = (_db.select(_db.appSettings)
      ..where((t) => t.key.equals(key))
      ..limit(1));
    // Drift re-runs a query on ANY write to its table, so without
    // `distinct` every setting re-emits whenever any other one is
    // written — and a listener that writes a setting in response to
    // another (the errors screen marking the log as seen) loops forever.
    return query.watchSingleOrNull().map((row) => row?.value).distinct();
  }

  // ─── Typed accessors ───────────────────────────────────────────────

  Future<AppThemeMode> getThemeMode() async {
    return AppThemeMode.fromKey(await get(AppSettingKeys.themeMode));
  }

  /// Overwriting a stored pure-black mode (`amoled`, from before the
  /// pure-black switch) first turns the switch on, so choosing System or
  /// Dark does not quietly drop the black.
  Future<void> setThemeMode(AppThemeMode mode) => _db.transaction(() async {
    if (await get(AppSettingKeys.themeMode) == 'amoled' &&
        await get(AppSettingKeys.pureBlack) == null) {
      await set(AppSettingKeys.pureBlack, 'true');
    }
    await set(AppSettingKeys.themeMode, mode.key);
  });

  Stream<AppThemeMode> watchThemeMode() {
    return watch(AppSettingKeys.themeMode).map(AppThemeMode.fromKey);
  }

  Future<void> setColorTheme(AppColorTheme theme) =>
      set(AppSettingKeys.colorTheme, theme.key);

  Future<void> setPureBlack(bool on) =>
      set(AppSettingKeys.pureBlack, on ? 'true' : 'false');

  static const _themeChoiceKeys = [
    AppSettingKeys.colorTheme,
    AppSettingKeys.pureBlack,
    AppSettingKeys.legacyDarkStyle,
    AppSettingKeys.themeMode,
  ];

  static AppThemeChoice _themeChoiceOf(List<AppSettingEntity> rows) {
    String? valueOf(String key) {
      for (final r in rows) {
        if (r.key == key) return r.value;
      }
      return null;
    }

    return AppThemeChoice.fromStored(
      theme: valueOf(AppSettingKeys.colorTheme),
      pureBlack: valueOf(AppSettingKeys.pureBlack),
      legacyDarkStyle: valueOf(AppSettingKeys.legacyDarkStyle),
      legacyThemeMode: valueOf(AppSettingKeys.themeMode),
    );
  }

  /// One read of [watchThemeChoice]'s value.
  Future<AppThemeChoice> getThemeChoice() async => _themeChoiceOf(
    await (_db.select(
      _db.appSettings,
    )..where((t) => t.key.isIn(_themeChoiceKeys))).get(),
  );

  /// The colour theme and the pure-black switch, older stored shapes
  /// included (see [AppThemeChoice.fromStored]). All their rows are
  /// watched in one query, so the value never passes through a wrong
  /// one in between.
  Stream<AppThemeChoice> watchThemeChoice() {
    final query = _db.select(_db.appSettings)
      ..where((t) => t.key.isIn(_themeChoiceKeys));
    return query.watch().map(_themeChoiceOf).distinct();
  }

  /// Default OFF — anything other than the literal `"true"` is treated
  /// as "hide". Keeps the binary's behaviour safe even if the row gets
  /// corrupted or a future build writes a richer value.
  Future<bool> getShowNsfwSources() async {
    return (await get(AppSettingKeys.showNsfwSources)) == 'true';
  }

  Future<void> setShowNsfwSources(bool show) =>
      set(AppSettingKeys.showNsfwSources, show ? 'true' : 'false');

  /// Whether Waraq looks for a new version of itself once a day. On by
  /// default.
  Future<bool> getAppUpdateAutoCheck() async =>
      (await get(AppSettingKeys.appUpdateAutoCheck)) != 'false';

  Future<void> setAppUpdateAutoCheck(bool on) =>
      set(AppSettingKeys.appUpdateAutoCheck, on ? 'true' : 'false');

  Stream<bool> watchAppUpdateAutoCheck() =>
      watch(AppSettingKeys.appUpdateAutoCheck).map((v) => v != 'false');

  /// When Waraq last looked for a new version (ms since the epoch); 0 never.
  Future<int> getAppUpdateLastCheck() async =>
      int.tryParse(await get(AppSettingKeys.appUpdateLastCheck) ?? '') ?? 0;

  Future<void> setAppUpdateLastCheck(int ms) =>
      set(AppSettingKeys.appUpdateLastCheck, '$ms');

  /// The version the person chose to skip; empty for none.
  Future<String> getAppUpdateSkipped() async =>
      await get(AppSettingKeys.appUpdateSkipped) ?? '';

  Future<void> setAppUpdateSkipped(String version) =>
      set(AppSettingKeys.appUpdateSkipped, version);

  /// Default TRUE: an image is content the author put there, and an app
  /// that hides it by default looks like it is losing chapters.
  Future<bool> getReaderShowImages() async =>
      (await get(AppSettingKeys.readerShowImages)) != 'false';

  Future<void> setReaderShowImages(bool show) =>
      set(AppSettingKeys.readerShowImages, show ? 'true' : 'false');

  Future<bool> getDownloadChapterImages() async =>
      (await get(AppSettingKeys.downloadChapterImages)) != 'false';

  Future<void> setDownloadChapterImages(bool save) =>
      set(AppSettingKeys.downloadChapterImages, save ? 'true' : 'false');

  Stream<bool> watchDownloadChapterImages() =>
      watch(AppSettingKeys.downloadChapterImages).map((v) => v != 'false');

  Stream<bool> watchReaderShowImages() =>
      watch(AppSettingKeys.readerShowImages).map((v) => v != 'false');

  Stream<bool> watchShowNsfwSources() {
    return watch(AppSettingKeys.showNsfwSources).map((v) => v == 'true');
  }

  /// `null` ⇒ follow the system locale. A non-null `Locale('ar')`
  /// pins the app even when the device language disagrees. Parsed
  /// from a single BCP-47 tag; we don't try to round-trip
  /// region/script qualifiers because `AppLocalizations` doesn't
  /// vary by region.
  Future<Locale?> getLocale() async {
    return _parseLocale(await get(AppSettingKeys.locale));
  }

  /// Pass `null` to fall back to the system locale (deletes the row
  /// implicitly by writing the empty string — `getLocale` treats both
  /// the same).
  Future<void> setLocale(Locale? locale) =>
      set(AppSettingKeys.locale, locale?.languageCode ?? '');

  Stream<Locale?> watchLocale() {
    return watch(AppSettingKeys.locale).map(_parseLocale);
  }

  /// Parses a stored language tag into a SUPPORTED [Locale], or `null`
  /// (follow system) for empty/unrecognized values. Defensive against a
  /// junk or region-qualified tag the app can't actually render — every
  /// other typed accessor funnels bad input to a safe default, and this
  /// one now does too.
  static Locale? _parseLocale(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final code = raw.split(RegExp('[-_]')).first.toLowerCase();
    final supported = AppLocalizations.supportedLocales.any(
      (l) => l.languageCode == code,
    );
    return supported ? Locale(code) : null;
  }

  Future<ReaderThemePreset> getReaderThemePreset() async {
    return ReaderThemePreset.fromKey(
      await get(AppSettingKeys.readerThemePreset),
    );
  }

  Future<void> setReaderThemePreset(ReaderThemePreset preset) =>
      set(AppSettingKeys.readerThemePreset, preset.key);

  Stream<ReaderThemePreset> watchReaderThemePreset() {
    return watch(
      AppSettingKeys.readerThemePreset,
    ).map(ReaderThemePreset.fromKey);
  }

  /// Reader font size — int in `[12, 28]`. Missing / garbage values
  /// fall back to the default of 18.
  Future<int> getReaderFontSize() async {
    final raw = await get(AppSettingKeys.readerFontSize);
    return _clampFontSize(int.tryParse(raw ?? ''));
  }

  Future<void> setReaderFontSize(int size) =>
      set(AppSettingKeys.readerFontSize, '${_clampFontSize(size)}');

  Stream<int> watchReaderFontSize() {
    return watch(
      AppSettingKeys.readerFontSize,
    ).map((v) => _clampFontSize(int.tryParse(v ?? '')));
  }

  /// Reader line-height multiplier — double in `[1.4, 2.2]`. Defaults
  /// to 1.7 (Arabic-friendly).
  Future<double> getReaderLineHeight() async {
    final raw = await get(AppSettingKeys.readerLineHeight);
    return _clampLineHeight(double.tryParse(raw ?? ''));
  }

  Future<void> setReaderLineHeight(double height) => set(
    AppSettingKeys.readerLineHeight,
    _clampLineHeight(height).toStringAsFixed(2),
  );

  Stream<double> watchReaderLineHeight() {
    return watch(
      AppSettingKeys.readerLineHeight,
    ).map((v) => _clampLineHeight(double.tryParse(v ?? '')));
  }

  Future<ReaderTextAlign> getReaderTextAlign() async {
    return ReaderTextAlign.fromKey(await get(AppSettingKeys.readerTextAlign));
  }

  Future<void> setReaderTextAlign(ReaderTextAlign value) =>
      set(AppSettingKeys.readerTextAlign, value.key);

  Stream<ReaderTextAlign> watchReaderTextAlign() {
    return watch(AppSettingKeys.readerTextAlign).map(ReaderTextAlign.fromKey);
  }

  Future<ReaderMargin> getReaderMargin() async {
    return ReaderMargin.fromKey(await get(AppSettingKeys.readerMargin));
  }

  Future<void> setReaderMargin(ReaderMargin value) =>
      set(AppSettingKeys.readerMargin, value.key);

  Stream<ReaderMargin> watchReaderMargin() {
    return watch(AppSettingKeys.readerMargin).map(ReaderMargin.fromKey);
  }

  Future<ReaderTextWidth> getReaderTextWidth() async {
    return ReaderTextWidth.fromKey(await get(AppSettingKeys.readerTextWidth));
  }

  Future<void> setReaderTextWidth(ReaderTextWidth value) =>
      set(AppSettingKeys.readerTextWidth, value.key);

  Stream<ReaderTextWidth> watchReaderTextWidth() {
    return watch(AppSettingKeys.readerTextWidth).map(ReaderTextWidth.fromKey);
  }

  /// Paragraph spacing in em — clamped 0.4–1.5, default 0.7.
  Future<double> getReaderParagraphSpacing() async {
    final raw = await get(AppSettingKeys.readerParagraphSpacing);
    return _clampParagraphSpacing(double.tryParse(raw ?? ''));
  }

  Future<void> setReaderParagraphSpacing(double spacing) => set(
    AppSettingKeys.readerParagraphSpacing,
    _clampParagraphSpacing(spacing).toStringAsFixed(2),
  );

  Stream<double> watchReaderParagraphSpacing() {
    return watch(
      AppSettingKeys.readerParagraphSpacing,
    ).map((v) => _clampParagraphSpacing(double.tryParse(v ?? '')));
  }

  Future<LibraryViewMode> getLibraryViewMode() async {
    return LibraryViewMode.fromKey(await get(AppSettingKeys.libraryViewMode));
  }

  Future<void> setLibraryViewMode(LibraryViewMode mode) =>
      set(AppSettingKeys.libraryViewMode, mode.key);

  Stream<LibraryViewMode> watchLibraryViewMode() {
    return watch(AppSettingKeys.libraryViewMode).map(LibraryViewMode.fromKey);
  }

  Future<LibrarySort> getLibrarySort() async {
    return LibrarySort.fromKey(await get(AppSettingKeys.librarySort));
  }

  Future<void> setLibrarySort(LibrarySort sort) =>
      set(AppSettingKeys.librarySort, sort.key);

  Stream<LibrarySort> watchLibrarySort() {
    return watch(AppSettingKeys.librarySort).map(LibrarySort.fromKey);
  }

  Future<LibraryReadFilter> getLibraryReadFilter() async {
    return LibraryReadFilter.fromKey(
      await get(AppSettingKeys.libraryReadFilter),
    );
  }

  Future<void> setLibraryReadFilter(LibraryReadFilter v) =>
      set(AppSettingKeys.libraryReadFilter, v.key);

  Stream<LibraryReadFilter> watchLibraryReadFilter() {
    return watch(
      AppSettingKeys.libraryReadFilter,
    ).map(LibraryReadFilter.fromKey);
  }

  /// CSV → `Set<String>` for filter accessors. Empty string → empty set
  /// (= "no filter, show everything").
  static Set<String> _csvToSet(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const <String>{};
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
  }

  Future<Set<String>> getLibraryLanguageFilter() async =>
      _csvToSet(await get(AppSettingKeys.libraryLanguageFilter));

  Future<void> setLibraryLanguageFilter(Set<String> langs) =>
      set(AppSettingKeys.libraryLanguageFilter, langs.join(','));

  Stream<Set<String>> watchLibraryLanguageFilter() {
    return watch(AppSettingKeys.libraryLanguageFilter).map(_csvToSet);
  }

  Future<Set<String>> getExtensionLanguageFilter() async =>
      _csvToSet(await get(AppSettingKeys.extensionLanguageFilter));

  Future<void> setExtensionLanguageFilter(Set<String> langs) =>
      set(AppSettingKeys.extensionLanguageFilter, langs.join(','));

  Stream<Set<String>> watchExtensionLanguageFilter() {
    return watch(AppSettingKeys.extensionLanguageFilter).map(_csvToSet);
  }

  Future<Set<String>> getLibraryPluginFilter() async =>
      _csvToSet(await get(AppSettingKeys.libraryPluginFilter));

  Future<void> setLibraryPluginFilter(Set<String> plugins) =>
      set(AppSettingKeys.libraryPluginFilter, plugins.join(','));

  Stream<Set<String>> watchLibraryPluginFilter() {
    return watch(AppSettingKeys.libraryPluginFilter).map(_csvToSet);
  }

  /// Library "filter by novel status" — a multi-select set of lowercased
  /// status values (`ongoing` / `completed` / `hiatus` / …). Empty = no
  /// filter. Mirrors the language/plugin filter accessors.
  Future<Set<String>> getLibraryStatusFilter() async =>
      _csvToSet(await get(AppSettingKeys.libraryStatusFilter));

  Future<void> setLibraryStatusFilter(Set<String> statuses) =>
      set(AppSettingKeys.libraryStatusFilter, statuses.join(','));

  Stream<Set<String>> watchLibraryStatusFilter() {
    return watch(AppSettingKeys.libraryStatusFilter).map(_csvToSet);
  }

  /// `null` (or invalid) → All categories.
  Future<int?> getLibraryCategoryId() async {
    final raw = await get(AppSettingKeys.libraryCategoryId);
    final parsed = int.tryParse(raw ?? '');
    return (parsed == null || parsed < 0) ? null : parsed;
  }

  Future<void> setLibraryCategoryId(int? id) =>
      set(AppSettingKeys.libraryCategoryId, id == null ? '' : '$id');

  Stream<int?> watchLibraryCategoryId() {
    return watch(AppSettingKeys.libraryCategoryId).map((v) {
      final parsed = int.tryParse(v ?? '');
      return (parsed == null || parsed < 0) ? null : parsed;
    });
  }

  // ─── Network ───────────────────────────────────────────────────────

  /// Effective UA — the user's stored override if non-empty, else the
  /// built-in [defaultUserAgent].
  Future<String> getUserAgent() async {
    final raw = (await get(AppSettingKeys.userAgent))?.trim();
    return (raw == null || raw.isEmpty) ? defaultUserAgent : raw;
  }

  /// The raw stored override — `null` when the user hasn't customized it,
  /// so the UI can distinguish "using the default" from a custom value.
  Future<String?> getUserAgentOverride() async {
    final raw = (await get(AppSettingKeys.userAgent))?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  /// Stores [ua] as the override. A null/blank value — or one exactly
  /// equal to [defaultUserAgent] — clears it (resets to the default).
  Future<void> setUserAgent(String? ua) {
    final v = stripSurroundingQuotes(ua ?? '');
    return set(AppSettingKeys.userAgent, v == defaultUserAgent ? '' : v);
  }

  /// Effective UA stream — emits [defaultUserAgent] whenever cleared.
  Stream<String> watchUserAgent() {
    return watch(AppSettingKeys.userAgent).map((raw) {
      final v = raw?.trim();
      return (v == null || v.isEmpty) ? defaultUserAgent : v;
    });
  }

  // ─── Simple booleans ───────────────────────────────────────────────

  /// Reads a boolean key. Absent or unparseable falls back to
  /// [orElse] — every boolean setting therefore has one place where its
  /// default is stated, rather than one per call site.
  Future<bool> _getBool(String key, {required bool orElse}) async {
    final raw = (await get(key))?.trim().toLowerCase();
    if (raw == 'true') return true;
    if (raw == 'false') return false;
    return orElse;
  }

  Future<void> _setBool(String key, bool value) => set(key, '$value');

  Stream<bool> _watchBool(String key, {required bool orElse}) {
    return watch(key).map((raw) {
      final v = raw?.trim().toLowerCase();
      if (v == 'true') return true;
      if (v == 'false') return false;
      return orElse;
    });
  }

  // ─── Downloads ─────────────────────────────────────────────────────

  /// How many different sources may be downloaded from concurrently.
  ///
  /// One download per source is the invariant the value does NOT
  /// control — that is enforced in `DownloadService` regardless. This
  /// only widens how many *sites* are worked at once, which is why
  /// raising it doesn't make us a worse citizen of any single site.
  Future<int> getParallelSourceLimit() async {
    final raw = await get(AppSettingKeys.parallelSourceLimit);
    return _clampParallelSources(int.tryParse(raw ?? ''));
  }

  Future<void> setParallelSourceLimit(int value) => set(
    AppSettingKeys.parallelSourceLimit,
    '${_clampParallelSources(value)}',
  );

  Stream<int> watchParallelSourceLimit() => watch(
    AppSettingKeys.parallelSourceLimit,
  ).map((v) => _clampParallelSources(int.tryParse(v ?? '')));

  static int _clampParallelSources(int? v) => (v ?? 3).clamp(1, 5);

  /// Chapters downloaded at once from ONE source — see
  /// [AppSettingKeys.parallelChapterLimit].
  Future<int> getParallelChapterLimit() async {
    final raw = await get(AppSettingKeys.parallelChapterLimit);
    return _clampParallelChapters(int.tryParse(raw ?? ''));
  }

  Future<void> setParallelChapterLimit(int value) => set(
    AppSettingKeys.parallelChapterLimit,
    '${_clampParallelChapters(value)}',
  );

  Stream<int> watchParallelChapterLimit() => watch(
    AppSettingKeys.parallelChapterLimit,
  ).map((v) => _clampParallelChapters(int.tryParse(v ?? '')));

  static int _clampParallelChapters(int? v) => (v ?? 3).clamp(1, 3);

  /// Chapters to queue ahead of the one being read (0 = off).
  ///
  /// The point is that reading stays ahead of the network: by the time
  /// you reach the end of a chapter, the next few are already on disk.
  Future<int> getDownloadAhead() async {
    final raw = await get(AppSettingKeys.downloadAhead);
    return _clampDownloadAhead(int.tryParse(raw ?? ''));
  }

  Future<void> setDownloadAhead(int value) =>
      set(AppSettingKeys.downloadAhead, '${_clampDownloadAhead(value)}');

  Stream<int> watchDownloadAhead() => watch(
    AppSettingKeys.downloadAhead,
  ).map((v) => _clampDownloadAhead(int.tryParse(v ?? '')));

  static int _clampDownloadAhead(int? v) => (v ?? 0).clamp(0, 10);

  /// How many read chapters keep their downloads (-1 = never delete).
  Future<int> getKeepReadChapters() async {
    final raw = await get(AppSettingKeys.keepReadChapters);
    return _clampKeepRead(int.tryParse(raw ?? ''));
  }

  Future<void> setKeepReadChapters(int value) =>
      set(AppSettingKeys.keepReadChapters, '${_clampKeepRead(value)}');

  Stream<int> watchKeepReadChapters() => watch(
    AppSettingKeys.keepReadChapters,
  ).map((v) => _clampKeepRead(int.tryParse(v ?? '')));

  /// Anything unparseable becomes -1 (never delete). Erring toward
  /// keeping files is the only safe direction for a destructive setting.
  static int _clampKeepRead(int? v) => (v ?? -1).clamp(-1, 20);

  // ─── Reader behaviour ──────────────────────────────────────────────

  Future<bool> getReaderImmersive() =>
      _getBool(AppSettingKeys.readerImmersive, orElse: true);

  Future<void> setReaderImmersive(bool v) =>
      _setBool(AppSettingKeys.readerImmersive, v);

  Stream<bool> watchReaderImmersive() =>
      _watchBool(AppSettingKeys.readerImmersive, orElse: true);

  Future<bool> getReaderKeepScreenOn() =>
      _getBool(AppSettingKeys.readerKeepScreenOn, orElse: true);

  Future<void> setReaderKeepScreenOn(bool v) =>
      _setBool(AppSettingKeys.readerKeepScreenOn, v);

  Stream<bool> watchReaderKeepScreenOn() =>
      _watchBool(AppSettingKeys.readerKeepScreenOn, orElse: true);

  Future<bool> getReaderShowClockBattery() =>
      _getBool(AppSettingKeys.readerShowClockBattery, orElse: true);

  Future<void> setReaderShowClockBattery(bool v) =>
      _setBool(AppSettingKeys.readerShowClockBattery, v);

  Stream<bool> watchReaderShowClockBattery() =>
      _watchBool(AppSettingKeys.readerShowClockBattery, orElse: true);

  Future<bool> getReaderHideHarakat() =>
      _getBool(AppSettingKeys.readerHideHarakat, orElse: false);

  Future<void> setReaderHideHarakat(bool v) =>
      _setBool(AppSettingKeys.readerHideHarakat, v);

  Stream<bool> watchReaderHideHarakat() =>
      _watchBool(AppSettingKeys.readerHideHarakat, orElse: false);

  Future<bool> getReaderShowProgress() =>
      _getBool(AppSettingKeys.readerShowProgress, orElse: true);

  Future<void> setReaderShowProgress(bool v) =>
      _setBool(AppSettingKeys.readerShowProgress, v);

  Stream<bool> watchReaderShowProgress() =>
      _watchBool(AppSettingKeys.readerShowProgress, orElse: true);

  // ─── Privacy / offline modes ───────────────────────────────────────

  Future<bool> getIncognitoMode() =>
      _getBool(AppSettingKeys.incognitoMode, orElse: false);

  Future<void> setIncognitoMode(bool v) =>
      _setBool(AppSettingKeys.incognitoMode, v);

  Stream<bool> watchIncognitoMode() =>
      _watchBool(AppSettingKeys.incognitoMode, orElse: false);

  Future<bool> getDownloadedOnlyMode() =>
      _getBool(AppSettingKeys.downloadedOnlyMode, orElse: false);

  Future<void> setDownloadedOnlyMode(bool v) =>
      _setBool(AppSettingKeys.downloadedOnlyMode, v);

  Stream<bool> watchDownloadedOnlyMode() =>
      _watchBool(AppSettingKeys.downloadedOnlyMode, orElse: false);

  Future<DownloadCheckFrequency> getDownloadCheckFrequency() async =>
      DownloadCheckFrequency.fromKey(
        await get(AppSettingKeys.downloadsAutoCheck),
      );

  Future<void> setDownloadCheckFrequency(DownloadCheckFrequency f) =>
      set(AppSettingKeys.downloadsAutoCheck, f.key);

  Stream<DownloadCheckFrequency> watchDownloadCheckFrequency() => watch(
    AppSettingKeys.downloadsAutoCheck,
  ).map(DownloadCheckFrequency.fromKey);

  Future<DateTime?> getLastReindexAt() async {
    final raw = await get(AppSettingKeys.downloadsLastReindexAt);
    return (raw == null || raw.isEmpty) ? null : DateTime.tryParse(raw);
  }

  Future<void> stampReindexNow([DateTime? at]) => set(
    AppSettingKeys.downloadsLastReindexAt,
    (at ?? DateTime.now()).toIso8601String(),
  );

  // ─── Browse ────────────────────────────────────────────────────────

  Future<bool> getHideInLibraryResults() =>
      _getBool(AppSettingKeys.hideInLibraryResults, orElse: false);

  Future<void> setHideInLibraryResults(bool v) =>
      _setBool(AppSettingKeys.hideInLibraryResults, v);

  Stream<bool> watchHideInLibraryResults() =>
      _watchBool(AppSettingKeys.hideInLibraryResults, orElse: false);

  Future<void> setGlobalSearchOnlyWithResults(bool v) =>
      _setBool(AppSettingKeys.globalSearchOnlyWithResults, v);

  Stream<bool> watchGlobalSearchOnlyWithResults() =>
      _watchBool(AppSettingKeys.globalSearchOnlyWithResults, orElse: false);

  // ─── Security ──────────────────────────────────────────────────────

  Future<AppLockMode> getAppLockMode() async =>
      AppLockMode.fromKey(await get(AppSettingKeys.appLockMode));

  Future<void> setAppLockMode(AppLockMode m) =>
      set(AppSettingKeys.appLockMode, m.key);

  Stream<AppLockMode> watchAppLockMode() =>
      watch(AppSettingKeys.appLockMode).map(AppLockMode.fromKey);

  // ─── Navigation ────────────────────────────────────────────────────

  Future<NavStyle> getNavStyle() async =>
      NavStyle.fromKey(await get(AppSettingKeys.navStyle));

  Future<void> setNavStyle(NavStyle v) => set(AppSettingKeys.navStyle, v.key);

  Stream<NavStyle> watchNavStyle() =>
      watch(AppSettingKeys.navStyle).map(NavStyle.fromKey);

  Future<NavLabels> getNavLabels() async =>
      NavLabels.fromKey(await get(AppSettingKeys.navLabels));

  Future<void> setNavLabels(NavLabels v) =>
      set(AppSettingKeys.navLabels, v.key);

  Stream<NavLabels> watchNavLabels() =>
      watch(AppSettingKeys.navLabels).map(NavLabels.fromKey);

  Future<bool> getShowUpdatesTab() =>
      _getBool(AppSettingKeys.navShowUpdatesTab, orElse: true);

  Future<void> setShowUpdatesTab(bool v) =>
      _setBool(AppSettingKeys.navShowUpdatesTab, v);

  Stream<bool> watchShowUpdatesTab() =>
      _watchBool(AppSettingKeys.navShowUpdatesTab, orElse: true);

  Future<bool> getShowHistoryTab() =>
      _getBool(AppSettingKeys.navShowHistoryTab, orElse: true);

  Future<void> setShowHistoryTab(bool v) =>
      _setBool(AppSettingKeys.navShowHistoryTab, v);

  Stream<bool> watchShowHistoryTab() =>
      _watchBool(AppSettingKeys.navShowHistoryTab, orElse: true);

  // ─── Background updates and notifications ──────────────────────────

  Future<AutoUpdateInterval> getAutoUpdateInterval() async =>
      AutoUpdateInterval.fromKey(await get(AppSettingKeys.autoUpdateInterval));

  Future<void> setAutoUpdateInterval(AutoUpdateInterval v) =>
      set(AppSettingKeys.autoUpdateInterval, v.key);

  Stream<AutoUpdateInterval> watchAutoUpdateInterval() =>
      watch(AppSettingKeys.autoUpdateInterval).map(AutoUpdateInterval.fromKey);

  Future<UpdateRestrictions> getUpdateRestrictions() async =>
      UpdateRestrictions(
        wifiOnly: await _getBool(
          AppSettingKeys.autoUpdateWifiOnly,
          orElse: true,
        ),
        chargingOnly: await _getBool(
          AppSettingKeys.autoUpdateChargingOnly,
          orElse: false,
        ),
      );

  Future<void> setUpdateWifiOnly(bool v) =>
      _setBool(AppSettingKeys.autoUpdateWifiOnly, v);

  Future<void> setUpdateChargingOnly(bool v) =>
      _setBool(AppSettingKeys.autoUpdateChargingOnly, v);

  Stream<bool> watchUpdateWifiOnly() =>
      _watchBool(AppSettingKeys.autoUpdateWifiOnly, orElse: true);

  Stream<bool> watchUpdateChargingOnly() =>
      _watchBool(AppSettingKeys.autoUpdateChargingOnly, orElse: false);

  Future<Set<SmartUpdateRule>> getSmartUpdateRules() async =>
      SmartUpdateRule.decode(await get(AppSettingKeys.librarySmartUpdate));

  Future<void> setSmartUpdateRules(Set<SmartUpdateRule> rules) =>
      set(AppSettingKeys.librarySmartUpdate, SmartUpdateRule.encode(rules));

  Stream<Set<SmartUpdateRule>> watchSmartUpdateRules() =>
      watch(AppSettingKeys.librarySmartUpdate).map(SmartUpdateRule.decode);

  /// Read-modify-write in one transaction. A switch that computes the new
  /// set from the value it last DISPLAYED loses the first of two quick
  /// taps — both start from the same snapshot. Drift runs transactions one
  /// after another, so each change here starts from the stored value.
  Future<void> updateSmartUpdateRules(
    Set<SmartUpdateRule> Function(Set<SmartUpdateRule> current) change,
  ) => _db.transaction(
    () async => setSmartUpdateRules(change(await getSmartUpdateRules())),
  );

  /// See [updateSmartUpdateRules].
  Future<void> updateLibraryUpdateCategories(
    CategoryScope Function(CategoryScope current) change,
  ) => _db.transaction(
    () async =>
        setLibraryUpdateCategories(change(await getLibraryUpdateCategories())),
  );

  /// See [updateSmartUpdateRules].
  Future<void> updateDownloadNewCategories(
    CategoryScope Function(CategoryScope current) change,
  ) => _db.transaction(
    () async =>
        setDownloadNewCategories(change(await getDownloadNewCategories())),
  );

  Future<CategoryScope> getLibraryUpdateCategories() async =>
      CategoryScope.decode(await get(AppSettingKeys.libraryUpdateCategories));

  Future<void> setLibraryUpdateCategories(CategoryScope scope) =>
      set(AppSettingKeys.libraryUpdateCategories, scope.encode());

  Stream<CategoryScope> watchLibraryUpdateCategories() =>
      watch(AppSettingKeys.libraryUpdateCategories).map(CategoryScope.decode);

  /// Default OFF, as in Mihon: downloading is storage and data the user
  /// should opt into, not discover.
  Future<bool> getDownloadNewChapters() =>
      _getBool(AppSettingKeys.downloadNewChapters, orElse: false);

  Future<void> setDownloadNewChapters(bool v) =>
      _setBool(AppSettingKeys.downloadNewChapters, v);

  Stream<bool> watchDownloadNewChapters() =>
      _watchBool(AppSettingKeys.downloadNewChapters, orElse: false);

  Future<CategoryScope> getDownloadNewCategories() async =>
      CategoryScope.decode(await get(AppSettingKeys.downloadNewCategories));

  Future<void> setDownloadNewCategories(CategoryScope scope) =>
      set(AppSettingKeys.downloadNewCategories, scope.encode());

  Stream<CategoryScope> watchDownloadNewCategories() =>
      watch(AppSettingKeys.downloadNewCategories).map(CategoryScope.decode);

  Future<bool> getNotifyNewChapters() =>
      _getBool(AppSettingKeys.notifyNewChapters, orElse: true);

  Future<bool> getNotifyDownloads() =>
      _getBool(AppSettingKeys.notifyDownloads, orElse: true);

  Future<void> setNotifyNewChapters(bool v) =>
      _setBool(AppSettingKeys.notifyNewChapters, v);

  Future<void> setNotifyDownloads(bool v) =>
      _setBool(AppSettingKeys.notifyDownloads, v);

  Stream<bool> watchNotifyNewChapters() =>
      _watchBool(AppSettingKeys.notifyNewChapters, orElse: true);

  Stream<bool> watchNotifyDownloads() =>
      _watchBool(AppSettingKeys.notifyDownloads, orElse: true);

  // ─── Source health ────────────────────────────────────────────

  /// Sources that failed outright on the last library refresh, mapped
  /// to when that was.
  ///
  /// Written by the refresh sweep, read by Browse and Migrate so a
  /// source that has stopped answering is labelled where the user picks
  /// one — rather than only after they have committed to it and are
  /// staring at an empty list.
  Future<Map<String, DateTime>> getFailingSources() async =>
      _decodeFailingSources(await get(AppSettingKeys.failingSources));

  Future<void> setFailingSources(Map<String, DateTime> failing) => set(
    AppSettingKeys.failingSources,
    jsonEncode({
      for (final e in failing.entries) e.key: e.value.toIso8601String(),
    }),
  );

  Stream<Map<String, DateTime>> watchFailingSources() =>
      watch(AppSettingKeys.failingSources).map(_decodeFailingSources);

  static Map<String, DateTime> _decodeFailingSources(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final out = <String, DateTime>{};
      for (final entry in decoded.entries) {
        final at = DateTime.tryParse('${entry.value}');
        if (at != null) out['${entry.key}'] = at;
      }
      return out;
    } catch (_) {
      // A corrupt value must not brick settings reads — an unknown
      // health map just means "nothing known to be broken".
      return const {};
    }
  }

  Future<bool> getSecureScreen() =>
      _getBool(AppSettingKeys.secureScreen, orElse: false);

  Future<void> setSecureScreen(bool v) =>
      _setBool(AppSettingKeys.secureScreen, v);

  Stream<bool> watchSecureScreen() =>
      _watchBool(AppSettingKeys.secureScreen, orElse: false);

  // ─── Tri-state library filters ─────────────────────────────────────

  Future<TriState> _getTri(String key) async =>
      TriState.fromKey(await get(key));

  Future<void> _setTri(String key, TriState v) => set(key, v.key);

  Stream<TriState> _watchTri(String key) => watch(key).map(TriState.fromKey);

  Future<TriState> getLibraryDownloadedFilter() =>
      _getTri(AppSettingKeys.libraryDownloadedFilter);
  Future<void> setLibraryDownloadedFilter(TriState v) =>
      _setTri(AppSettingKeys.libraryDownloadedFilter, v);
  Stream<TriState> watchLibraryDownloadedFilter() =>
      _watchTri(AppSettingKeys.libraryDownloadedFilter);

  Future<TriState> getLibraryStartedFilter() =>
      _getTri(AppSettingKeys.libraryStartedFilter);
  Future<void> setLibraryStartedFilter(TriState v) =>
      _setTri(AppSettingKeys.libraryStartedFilter, v);
  Stream<TriState> watchLibraryStartedFilter() =>
      _watchTri(AppSettingKeys.libraryStartedFilter);

  Future<TriState> getLibraryBookmarkedFilter() =>
      _getTri(AppSettingKeys.libraryBookmarkedFilter);
  Future<void> setLibraryBookmarkedFilter(TriState v) =>
      _setTri(AppSettingKeys.libraryBookmarkedFilter, v);
  Stream<TriState> watchLibraryBookmarkedFilter() =>
      _watchTri(AppSettingKeys.libraryBookmarkedFilter);

  // ─── Library badges ────────────────────────────────────────────────

  Future<void> setLibraryUnreadBadge(bool v) =>
      _setBool(AppSettingKeys.libraryUnreadBadge, v);

  Stream<bool> watchLibraryUnreadBadge() =>
      _watchBool(AppSettingKeys.libraryUnreadBadge, orElse: true);

  Future<void> setLibraryDownloadBadge(bool v) =>
      _setBool(AppSettingKeys.libraryDownloadBadge, v);

  Stream<bool> watchLibraryDownloadBadge() =>
      _watchBool(AppSettingKeys.libraryDownloadBadge, orElse: false);

  // ─── Refresh timestamps ────────────────────────────────────────────

  Future<DateTime?> getLastRefreshedAt() async {
    return _parseIso(await get(AppSettingKeys.updatesLastRefreshedAt));
  }

  Future<DateTime?> getPreviousRefreshedAt() async {
    return _parseIso(await get(AppSettingKeys.updatesPreviousRefreshedAt));
  }

  Stream<DateTime?> watchLastRefreshedAt() {
    return watch(AppSettingKeys.updatesLastRefreshedAt).map(_parseIso);
  }

  Stream<DateTime?> watchPreviousRefreshedAt() {
    return watch(AppSettingKeys.updatesPreviousRefreshedAt).map(_parseIso);
  }

  Stream<DateTime?> watchUpdatesSeenAt() =>
      watch(AppSettingKeys.updatesSeenAt).map(_parseIso);

  /// Everything in Updates up to [now] counts as seen.
  Future<void> markUpdatesSeen([DateTime? now]) => set(
    AppSettingKeys.updatesSeenAt,
    (now ?? DateTime.now()).toIso8601String(),
  );

  /// Shifts the current "last refreshed" timestamp into the "previous"
  /// slot and writes [now] as the new current. Called by
  /// [LibraryRefreshService] after a successful refresh sweep. The two
  /// writes happen sequentially against the same `app_settings` table;
  /// the underlying Drift stream emits twice but readers always see a
  /// consistent pair within one frame.
  Future<void> stampRefreshNow([DateTime? now]) async {
    final stamp = now ?? DateTime.now();
    final prior = await get(AppSettingKeys.updatesLastRefreshedAt);
    if (prior != null && prior.isNotEmpty) {
      await set(AppSettingKeys.updatesPreviousRefreshedAt, prior);
    }
    await set(AppSettingKeys.updatesLastRefreshedAt, stamp.toIso8601String());
  }
}

DateTime? _parseIso(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw);
}

// ─── Internal clamps so service callers don't have to repeat them ──

int _clampFontSize(int? raw) {
  if (raw == null) return 18;
  if (raw < 12) return 12;
  if (raw > 28) return 28;
  return raw;
}

double _clampLineHeight(double? raw) {
  if (raw == null || raw.isNaN) return 1.7;
  if (raw < 1.4) return 1.4;
  if (raw > 2.2) return 2.2;
  return raw;
}

double _clampParagraphSpacing(double? raw) {
  if (raw == null || raw.isNaN) return 0.7;
  if (raw < 0.4) return 0.4;
  if (raw > 1.5) return 1.5;
  return raw;
}

final appSettingsServiceProvider = Provider<AppSettingsService>((ref) {
  return AppSettingsService(ref.watch(databaseProvider));
});

/// Reactive `AppThemeMode` for `MaterialApp.themeMode`. Defaults to
/// `system` until the first DB read resolves — the underlying stream
/// emits immediately for missing rows, so the initial `system` only
/// shows for one frame on cold start.
final appThemeModeProvider = StreamProvider<AppThemeMode>((ref) {
  return ref.watch(appSettingsServiceProvider).watchThemeMode();
});

/// The colour theme and the pure-black switch.
final appThemeChoiceProvider = StreamProvider<AppThemeChoice>((ref) {
  return ref.watch(appSettingsServiceProvider).watchThemeChoice();
});

/// Reactive "Show NSFW sources" boolean. Browse-side filters
/// `ref.watch(...)` this and exclude `isNsfw == true` rows when the
/// value resolves to `false` (the default).
final showNsfwSourcesProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchShowNsfwSources();
});

final autoUpdateIntervalProvider = StreamProvider<AutoUpdateInterval>(
  (ref) => ref.watch(appSettingsServiceProvider).watchAutoUpdateInterval(),
);

final updateWifiOnlyProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchUpdateWifiOnly(),
);

final updateChargingOnlyProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchUpdateChargingOnly(),
);

final notifyNewChaptersProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchNotifyNewChapters(),
);

final notifyDownloadsProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchNotifyDownloads(),
);

final smartUpdateRulesProvider = StreamProvider<Set<SmartUpdateRule>>(
  (ref) => ref.watch(appSettingsServiceProvider).watchSmartUpdateRules(),
);

final libraryUpdateCategoriesProvider = StreamProvider<CategoryScope>(
  (ref) => ref.watch(appSettingsServiceProvider).watchLibraryUpdateCategories(),
);

final downloadNewChaptersProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchDownloadNewChapters(),
);

final downloadNewCategoriesProvider = StreamProvider<CategoryScope>(
  (ref) => ref.watch(appSettingsServiceProvider).watchDownloadNewCategories(),
);

/// Restrictions as one value, so the scheduler reads a single thing.
final updateRestrictionsProvider = Provider<UpdateRestrictions>((ref) {
  return UpdateRestrictions(
    wifiOnly: ref.watch(updateWifiOnlyProvider).valueOrNull ?? true,
    chargingOnly: ref.watch(updateChargingOnlyProvider).valueOrNull ?? false,
  );
});

final navStyleProvider = StreamProvider<NavStyle>(
  (ref) => ref.watch(appSettingsServiceProvider).watchNavStyle(),
);

final navLabelsProvider = StreamProvider<NavLabels>(
  (ref) => ref.watch(appSettingsServiceProvider).watchNavLabels(),
);

final showUpdatesTabProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchShowUpdatesTab(),
);

final showHistoryTabProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchShowHistoryTab(),
);

/// The bottom nav's shape, density and destination set as one value.
///
/// Derived rather than four separate `watch`es at the call site: the nav
/// depends on all four, and watching them individually would rebuild it
/// up to four times for a single settings change. Falling back to the
/// defaults while the streams are still loading is deliberate — the nav
/// must paint on the very first frame, and the defaults are what an
/// untouched install shows anyway.
typedef NavPreferences = ({
  NavStyle style,
  NavLabels labels,
  bool showUpdates,
  bool showHistory,
});

final navPreferencesProvider = Provider<NavPreferences>((ref) {
  return (
    style: ref.watch(navStyleProvider).valueOrNull ?? NavStyle.anchored,
    labels: ref.watch(navLabelsProvider).valueOrNull ?? NavLabels.all,
    showUpdates: ref.watch(showUpdatesTabProvider).valueOrNull ?? true,
    showHistory: ref.watch(showHistoryTabProvider).valueOrNull ?? true,
  );
});

/// Sources whose every library novel failed on the last refresh,
/// mapped to when they first went quiet. Empty map = nothing known to
/// be broken.
final failingSourcesProvider = StreamProvider<Map<String, DateTime>>((ref) {
  return ref.watch(appSettingsServiceProvider).watchFailingSources();
});

/// Reactive `Locale?` for `MaterialApp.locale`. `null` means follow
/// the system. Live — flipping the picker rebuilds the app under the
/// new locale in the same frame.
final appLocaleProvider = StreamProvider<Locale?>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLocale();
});

/// Reactive reader-screen theme preset. `ReaderScreen` watches this
/// and rebuilds its body bg + text colours when the user flips the
/// picker — see `resolveReaderColors` for the (bg, text) tuple.
final downloadChapterImagesProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchDownloadChapterImages();
});

final readerShowImagesProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderShowImages();
});

final readerThemePresetProvider = StreamProvider<ReaderThemePreset>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderThemePreset();
});

/// Reactive reader paragraph font size (int, 12–28). Drives the
/// reader-settings-sheet slider and is read by paragraph widgets.
final readerFontSizeProvider = StreamProvider<int>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderFontSize();
});

/// Reactive reader line-height multiplier (double, 1.4–2.2).
final readerLineHeightProvider = StreamProvider<double>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderLineHeight();
});

final readerTextAlignProvider = StreamProvider<ReaderTextAlign>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderTextAlign();
});

final readerMarginProvider = StreamProvider<ReaderMargin>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderMargin();
});

final readerTextWidthProvider = StreamProvider<ReaderTextWidth>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderTextWidth();
});

/// Reactive paragraph spacing in em (double, 0.4–1.5).
final readerParagraphSpacingProvider = StreamProvider<double>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderParagraphSpacing();
});

final libraryViewModeProvider = StreamProvider<LibraryViewMode>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryViewMode();
});

final librarySortProvider = StreamProvider<LibrarySort>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibrarySort();
});

final libraryReadFilterProvider = StreamProvider<LibraryReadFilter>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryReadFilter();
});

final libraryLanguageFilterProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryLanguageFilter();
});

final libraryPluginFilterProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryPluginFilter();
});

final libraryStatusFilterProvider = StreamProvider<Set<String>>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryStatusFilter();
});

final libraryCategoryIdProvider = StreamProvider<int?>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryCategoryId();
});

/// Reactive "last refreshed" timestamp — Updates AppBar reads this for
/// the "Refreshed Xm ago" subtitle. `null` → never refreshed.
final lastRefreshedAtProvider = StreamProvider<DateTime?>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLastRefreshedAt();
});

/// Reactive "previous refresh" timestamp — Updates rows compare each
/// chapter's `dateUpload` against this to decide whether to render a
/// "NEW" pill. `null` → no comparison (no badge shown).
final previousRefreshedAtProvider = StreamProvider<DateTime?>((ref) {
  return ref.watch(appSettingsServiceProvider).watchPreviousRefreshedAt();
});

/// Reactive effective User-Agent. The settings UI watches this to show
/// the current value; `dioProvider` bridges it into [UserAgentStore] so
/// the running Dio's [UserAgentInterceptor] picks up edits live.
final userAgentProvider = StreamProvider<String>((ref) {
  return ref.watch(appSettingsServiceProvider).watchUserAgent();
});

/// How many sources may download concurrently (1–5, default 3).
final parallelSourceLimitProvider = StreamProvider<int>((ref) {
  return ref.watch(appSettingsServiceProvider).watchParallelSourceLimit();
});

/// How many chapters one source may download at once (1–3, default 3).
final parallelChapterLimitProvider = StreamProvider<int>((ref) {
  return ref.watch(appSettingsServiceProvider).watchParallelChapterLimit();
});

/// Chapters queued ahead of the one being read (0 = off).
final downloadAheadProvider = StreamProvider<int>((ref) {
  return ref.watch(appSettingsServiceProvider).watchDownloadAhead();
});

/// Sliding window of read chapters that keep their downloads
/// (-1 = never delete, the default).
final keepReadChaptersProvider = StreamProvider<int>((ref) {
  return ref.watch(appSettingsServiceProvider).watchKeepReadChapters();
});

/// How often the downloads folder is checked automatically.
final downloadCheckFrequencyProvider = StreamProvider<DownloadCheckFrequency>((
  ref,
) {
  return ref.watch(appSettingsServiceProvider).watchDownloadCheckFrequency();
});

/// Hide already-in-library results in Browse and search. Default OFF.
final hideInLibraryResultsProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchHideInLibraryResults();
});

/// Global search lists only sources with results. Default OFF.
final globalSearchOnlyWithResultsProvider = StreamProvider<bool>((ref) {
  return ref
      .watch(appSettingsServiceProvider)
      .watchGlobalSearchOnlyWithResults();
});

/// When the app should demand authentication again. Default never.
final appLockModeProvider = StreamProvider<AppLockMode>((ref) {
  return ref.watch(appSettingsServiceProvider).watchAppLockMode();
});

/// Android FLAG_SECURE. Default OFF.
final secureScreenProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchSecureScreen();
});

/// Tri-state "has downloaded chapters" filter.
final libraryDownloadedFilterProvider = StreamProvider<TriState>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryDownloadedFilter();
});

/// Tri-state "has been started" filter.
final libraryStartedFilterProvider = StreamProvider<TriState>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryStartedFilter();
});

/// Tri-state "has a bookmarked chapter" filter.
final libraryBookmarkedFilterProvider = StreamProvider<TriState>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryBookmarkedFilter();
});

/// Whether the reader hides the system bars with its own chrome.
final readerImmersiveProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderImmersive();
});

/// Keep the screen awake while reading (released when idle). Default ON.
final readerKeepScreenOnProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderKeepScreenOn();
});

/// Time + battery at the foot of the page in full screen. Default ON.
final readerShowClockBatteryProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderShowClockBattery();
});

/// Draw Arabic text without harakat. Default OFF.
final readerHideHarakatProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderHideHarakat();
});

/// Show the percentage-read readout in the reader. Default ON.
final readerShowProgressProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchReaderShowProgress();
});

/// Incognito — suppress history and read-state writes. Default OFF.
final incognitoModeProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchIncognitoMode();
});

/// Downloaded-only — hide un-downloaded novels, refuse network fetches.
/// Default OFF.
final downloadedOnlyModeProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchDownloadedOnlyMode();
});

/// Unread-count badge on library covers. Default ON.
final libraryUnreadBadgeProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryUnreadBadge();
});

/// Downloaded-count badge on library covers. Default OFF.
final libraryDownloadBadgeProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchLibraryDownloadBadge();
});

/// Resolves a [ReaderThemePreset] to the (background, text) colour
/// pair the reader screen should paint with. `followApp` returns
/// `null` for both — caller falls back to the active `ColorScheme`.
({Color? background, Color? text}) resolveReaderColors(
  ReaderThemePreset preset,
) {
  return switch (preset) {
    ReaderThemePreset.followApp => (background: null, text: null),
    ReaderThemePreset.light => (
      background: AppReaderPalette.lightBg,
      text: AppReaderPalette.lightText,
    ),
    ReaderThemePreset.sepia => (
      background: AppReaderPalette.sepiaBg,
      text: AppReaderPalette.sepiaText,
    ),
    ReaderThemePreset.dark => (
      background: AppReaderPalette.darkBg,
      text: AppReaderPalette.darkText,
    ),
    ReaderThemePreset.amoled => (
      background: AppReaderPalette.amoledBg,
      text: AppReaderPalette.amoledText,
    ),
  };
}

/// The floating dock's surface and border for a given reader palette.
///
/// The dock was handed the preset's TEXT colour and nothing else, so its
/// fill and border fell back to the app `ColorScheme` while the page
/// around it came from the preset. Reading in Sepia with the app in dark
/// mode put a charcoal pill on cream paper; the reverse — app light,
/// reader AMOLED — painted near-white icons on a near-white pill, which
/// is not a mismatch but an invisible control.
///
/// Derived from the page colours rather than given fixed values, so the
/// dock stays in the palette's own colour family: the fill is the page
/// lifted a few percent toward the text, which reads as raised without
/// introducing a colour the page does not contain.
({Color? surface, Color? border}) readerDockColors({
  required Color? background,
  required Color? text,
}) {
  // Following the app theme — the ColorScheme fallbacks are correct.
  if (background == null || text == null) return (surface: null, border: null);
  return (
    surface: Color.alphaBlend(text.withValues(alpha: 0.07), background),
    border: text.withValues(alpha: 0.20),
  );
}

/// The `MaterialApp.themeMode` for the user's [AppThemeMode].
ThemeMode resolveThemeMode(AppThemeMode mode) => switch (mode) {
  AppThemeMode.light => ThemeMode.light,
  AppThemeMode.dark => ThemeMode.dark,
  AppThemeMode.system => ThemeMode.system,
};
