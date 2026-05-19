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

import '../database/database.dart';
import '../database/database_provider.dart';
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
    final raw = await get(AppSettingKeys.locale);
    if (raw == null || raw.isEmpty) return null;
    return Locale(raw);
  }

  /// Pass `null` to fall back to the system locale (deletes the row
  /// implicitly by writing the empty string — `getLocale` treats both
  /// the same).
  Future<void> setLocale(Locale? locale) =>
      set(AppSettingKeys.locale, locale?.languageCode ?? '');

  Stream<Locale?> watchLocale() {
    return watch(AppSettingKeys.locale).map((v) {
      if (v == null || v.isEmpty) return null;
      return Locale(v);
    });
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
