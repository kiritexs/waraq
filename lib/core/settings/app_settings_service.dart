// App-wide key/value settings service.
//
// Persists arbitrary string values against the `app_settings` Drift
// table (ARCHITECTURE.md §17.4). Typed wrappers (`AppThemeMode` etc.)
// live alongside the raw `get`/`set`/`watch` so callers don't have to
// re-implement enum<->string serialization at every site.
//
// Performance note: theme/font lookups happen on every rebuild, so
// they're served from a Riverpod `StreamProvider` wrapping a Drift
// stream — the value cache is implicit (Drift dedups identical
// emissions, Riverpod dedups identical AsyncValues).

import 'package:drift/drift.dart';
import 'package:flutter/material.dart' show Color, Locale, ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../database/database.dart';
import '../database/database_provider.dart';
import '../network/user_agent.dart';
import '../theme/theme_tokens.dart';

/// User-selectable app theme mode. Maps to a `ThemeMode` + a choice of
/// `darkTheme` builder via [resolveThemeMode]:
///   - light  → ThemeMode.light + buildLightTheme
///   - dark   → ThemeMode.dark  + buildDarkTheme
///   - amoled → ThemeMode.dark  + buildAmoledTheme (pure-black surfaces)
///   - system → ThemeMode.system + buildDarkTheme
enum AppThemeMode {
  light,
  dark,
  amoled,
  system;

  static AppThemeMode fromKey(String? raw) {
    return switch (raw) {
      'light' => AppThemeMode.light,
      'dark' => AppThemeMode.dark,
      'amoled' => AppThemeMode.amoled,
      _ => AppThemeMode.system,
    };
  }

  String get key => name;
}

/// Library card layout — grid is the dense visual mode, list is the
/// information-dense row mode. ARCHITECTURE.md §18.2 / §18.4.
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

/// Library sort order. ARCHITECTURE.md §18.7. Default `title` matches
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

/// Reader text alignment (§19.5). `start` flows naturally with RTL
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

/// Reader horizontal margin preset (§19.5). The screen translates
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
  /// difference reads on both phone and desktop. The reader body is
  /// also max-width-capped (see ReaderScreen) so on wide windows the
  /// margin acts against a sensible 700dp column instead of the full
  /// window width.
  double get marginPx => switch (this) {
    ReaderMargin.narrow => 8,
    ReaderMargin.normal => 28,
    ReaderMargin.wide => 64,
  };
}

/// Reader-screen theme preset — INDEPENDENT of the app chrome theme.
/// A user can read in Sepia while the rest of the app sits in Dark,
/// or vice versa. ARCHITECTURE.md §17.5.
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

/// Setting key constants — keep in sync with ARCHITECTURE.md §17.4.
class AppSettingKeys {
  AppSettingKeys._();

  /// Stored as `AppThemeMode.key` (`light` / `dark` / `amoled` / `system`).
  static const String themeMode = 'app_theme_mode';

  /// Boolean — `"true"` shows 18+ plugins in Sources / Extensions /
  /// Available; anything else (including absence) hides them. Default
  /// OFF per ARCHITECTURE.md §15.3. Stored as `"true"` / `"false"` so
  /// the same `app_settings` text column serves every type.
  static const String showNsfwSources = 'show_nsfw_sources';

  /// BCP-47 locale tag — `"en"`, `"ar"`, etc. Absent or empty → follow
  /// the system locale (`MaterialApp.locale = null`). Restricted at
  /// the UI layer to whatever's in `AppLocalizations.supportedLocales`.
  static const String locale = 'app_locale';

  /// One of `ReaderThemePreset.key` (`followApp` / `light` / `sepia` /
  /// `dark` / `amoled`). Independent of the app theme — see §17.5.
  /// Default `followApp`.
  static const String readerThemePreset = 'reader_theme_preset';

  /// Reader paragraph font size in logical pixels. Clamped 12–28 at
  /// the UI layer (ARCHITECTURE.md §19.5). Default 18.
  static const String readerFontSize = 'reader_font_size';

  /// Reader paragraph `TextStyle.height` (line-height multiplier).
  /// Stored as a fixed-point string ('1.7') because the
  /// `app_settings` table only holds text. Clamped 1.4–2.2 at the UI
  /// layer. Default 1.7 (matches §19.5 Arabic default).
  static const String readerLineHeight = 'reader_line_height';

  /// Reader text alignment — `ReaderTextAlign.key` (`start` / `justify`).
  /// Default `start` per §19.5 ("Arabic looks broken without kashida").
  static const String readerTextAlign = 'reader_text_align';

  /// Reader horizontal margin — `ReaderMargin.key` (`narrow` / `normal`
  /// / `wide`). Default `normal`. The screen converts this to a
  /// concrete pixel padding (16 / 24 / 40 dp).
  static const String readerMargin = 'reader_margin';

  /// Paragraph spacing in em — clamped 0.4–1.5, default 0.7 per §19.5.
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

  /// Custom HTTP User-Agent for all source/plugin traffic. Empty/absent →
  /// the built-in [defaultUserAgent]. Mihon-style "Advanced" knob: lets a
  /// user paste their real browser's UA when a source's anti-bot is picky.
  static const String userAgent = 'network_user_agent';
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
    return query.watchSingleOrNull().map((row) => row?.value);
  }

  // ─── Typed accessors ───────────────────────────────────────────────

  Future<AppThemeMode> getThemeMode() async {
    return AppThemeMode.fromKey(await get(AppSettingKeys.themeMode));
  }

  Future<void> setThemeMode(AppThemeMode mode) =>
      set(AppSettingKeys.themeMode, mode.key);

  Stream<AppThemeMode> watchThemeMode() {
    return watch(AppSettingKeys.themeMode).map(AppThemeMode.fromKey);
  }

  /// Default OFF — anything other than the literal `"true"` is treated
  /// as "hide". Keeps the binary's behaviour safe even if the row gets
  /// corrupted or a future build writes a richer value.
  Future<bool> getShowNsfwSources() async {
    return (await get(AppSettingKeys.showNsfwSources)) == 'true';
  }

  Future<void> setShowNsfwSources(bool show) =>
      set(AppSettingKeys.showNsfwSources, show ? 'true' : 'false');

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
  /// fall back to the §19.5 default of 18.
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
  /// to 1.7 (Arabic-friendly per §19.5).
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

  /// Paragraph spacing in em — clamped 0.4–1.5, default 0.7 (§19.5).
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

/// Reactive "Show NSFW sources" boolean. Browse-side filters
/// `ref.watch(...)` this and exclude `isNsfw == true` rows when the
/// value resolves to `false` (the default).
final showNsfwSourcesProvider = StreamProvider<bool>((ref) {
  return ref.watch(appSettingsServiceProvider).watchShowNsfwSources();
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

/// Resolves the user's [AppThemeMode] selection into the
/// `MaterialApp` knobs. Returns `(materialMode, useAmoledDark)` so the
/// caller can pick the right `darkTheme` builder.
({ThemeMode materialMode, bool useAmoledDark}) resolveThemeMode(
  AppThemeMode mode,
) {
  return switch (mode) {
    AppThemeMode.light => (materialMode: ThemeMode.light, useAmoledDark: false),
    AppThemeMode.dark => (materialMode: ThemeMode.dark, useAmoledDark: false),
    AppThemeMode.amoled => (materialMode: ThemeMode.dark, useAmoledDark: true),
    AppThemeMode.system => (
      materialMode: ThemeMode.system,
      useAmoledDark: false,
    ),
  };
}
