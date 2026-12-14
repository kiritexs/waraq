// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// AppDatabase — Drift schema for the entire app.
//
// All tables live in this file (Drift's canonical layout). Columns,
// constraints, and indexes follow the spec verbatim. Schema
// changes go in `migration` with a bumped `schemaVersion`.

import 'package:drift/drift.dart';

import 'connection.dart';

part 'database.g.dart';

// ─── Tables ────────────────────────────────────────────────────────────

/// Saved + browsed novels. `inLibrary == true` means user added it.
@DataClassName('NovelEntity')
class Novels extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get sourceId => text()();
  TextColumn get url => text()();
  TextColumn get title => text()();
  TextColumn get author => text().nullable()();
  TextColumn get artist => text().nullable()();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get description => text().nullable()();

  /// BCP-47 language tag inherited from the source plugin (`ar`, `en`, …).
  TextColumn get language => text().nullable()();

  /// `ongoing` / `completed` / `hiatus` / `cancelled` / `licensed` /
  /// `publishing finished` / `unknown` (free-text; the badge renders the
  /// known ones and falls back to "Unknown").
  TextColumn get status => text().nullable()();

  /// JSON-serialised `List<String>` of genre tags.
  TextColumn get genres => text().nullable()();

  BoolColumn get inLibrary => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dateAdded => dateTime().nullable()();
  DateTimeColumn get lastUpdateCheck => dateTime().nullable()();

  /// When the novel was added to the library (`inLibrary` → true). Drives
  /// the Updates feed: only chapters first seen (`chapters.dateFetch`)
  /// AFTER this timestamp count as updates — everything present at add
  /// time is "backlog", not an update.
  DateTimeColumn get dateAddedToLibrary => dateTime().nullable()();

  /// NOT currently maintained — the Library computes unread counts live
  /// via `libraryUnreadCountsProvider` (a grouped query, now indexed).
  /// These columns are kept for a future denormalisation pass; don't
  /// read them as a source of truth until something writes them.
  IntColumn get unreadCount => integer().withDefault(const Constant(0))();
  IntColumn get lastReadChapterId => integer().nullable()();

  /// Future-proofing for image-based content; v1 reader stays text-only.
  BoolColumn get isManga => boolean().withDefault(const Constant(false))();

  /// Per-novel chapter-list preferences (filter / sort / display) as a
  /// compact JSON blob, so reopening a novel restores the user's chosen
  /// chapter view. Null → defaults. Encoded/decoded by `ChapterPrefs`.
  TextColumn get chapterPrefs => text().nullable()();

  /// Estimated days between releases, derived from the novel's own
  /// chapter dates by `estimateFetchInterval`. Null until the first
  /// refresh computes it.
  IntColumn get fetchInterval => integer().nullable()();

  /// When the next chapter is expected, from [fetchInterval] and the
  /// last release. Drives the Upcoming screen and lets a scheduled
  /// refresh skip novels that cannot have anything new. Null → treat as
  /// always due, so a novel added before this existed is never stuck.
  DateTimeColumn get nextUpdate => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {sourceId, url},
  ];
}

/// Chapters belonging to a novel.
@DataClassName('ChapterEntity')
class Chapters extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get novelId =>
      integer().references(Novels, #id, onDelete: KeyAction.cascade)();
  TextColumn get url => text()();
  TextColumn get name => text()();
  RealColumn get chapterNumber => real().nullable()();
  DateTimeColumn get dateUpload => dateTime().nullable()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  BoolColumn get isBookmarked => boolean().withDefault(const Constant(false))();

  /// Paragraph index + intra-paragraph fraction encoded as a single
  /// double. Stored as 0.0 until first read.
  RealColumn get scrollPosition => real().withDefault(const Constant(0.0))();

  DateTimeColumn get lastReadAt => dateTime().nullable()();

  /// Order returned by the source — preserve so chapter list doesn't
  /// re-sort after a refresh fetches more.
  IntColumn get sourceOrder => integer().nullable()();

  /// When this chapter row was FIRST inserted (set on insert, preserved
  /// across re-fetch upserts). The Updates feed uses this — not the
  /// source-provided `dateUpload`, which is frequently null for sources
  /// that publish relative dates (e.g. Arabic "منذ يومين") — to tell a
  /// freshly-appeared chapter from the backlog.
  DateTimeColumn get dateFetch => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {novelId, url},
  ];
}

/// Installed JS plugins. PK is the manifest `id` (e.g. `arabic_novels_xyz`).
@DataClassName('PluginEntity')
class Plugins extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get language => text()();
  TextColumn get version => text()();

  /// Where the plugin came from — used for updates and re-install on restore.
  TextColumn get repoUrl => text()();

  /// Source code itself. Re-fetchable from `repoUrl` so backups can omit it.
  TextColumn get jsCode => text()();

  TextColumn get iconPath => text().nullable()();
  BoolColumn get isNsfw => boolean().withDefault(const Constant(false))();
  DateTimeColumn get installedAt => dateTime().nullable()();

  /// User can disable without uninstalling — keeps library novels usable
  /// while pausing the source.
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Plugin repositories the user has added (decentralised model).
@DataClassName('PluginRepoEntity')
class PluginRepos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().nullable()();
  TextColumn get url => text().unique()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// The repository's per-language names, from the manifest's optional
  /// `repo.names`, as a JSON object (language code → name); null when it
  /// gave none. See `plugin_repos/data/repo_names.dart`.
  TextColumn get localizedNames => text().nullable()();
}

/// User-defined library categories ("Reading", "Plan to Read", …).
@DataClassName('CategoryEntity')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Many-to-many junction between Novels and Categories.
@DataClassName('NovelCategoryEntity')
class NovelCategories extends Table {
  IntColumn get novelId =>
      integer().references(Novels, #id, onDelete: KeyAction.cascade)();
  IntColumn get categoryId =>
      integer().references(Categories, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {novelId, categoryId};
}

/// Reading history entries — feeds the History tab.
@DataClassName('HistoryEntity')
class HistoryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get chapterId =>
      integer().references(Chapters, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get readAt => dateTime()();

  /// Optional analytics value — how long the chapter held focus. Nullable
  /// because some entries (resume mid-chapter) may not have a duration.
  IntColumn get readingDurationMs => integer().nullable()();
}

/// Where the reader stopped inside a chapter, to the paragraph: the item
/// at the top of the screen (0 is the title block, then the chapter's
/// blocks in order) and how far into it, 0..1.
///
/// `chapters.scrollPosition` (a fraction of the whole chapter's length)
/// could not do this: change the font size, the margins or the text
/// width, or re-fetch a chapter that grew, and the same fraction lands on
/// a different paragraph. A paragraph index survives all of those.
///
/// Its own table rather than columns on `chapters`, because the reader
/// saves this every couple of seconds while scrolling and every write to
/// `chapters` wakes every query watching it — Novel Details, the
/// library, Updates — for nothing. `chapters.scrollPosition` stays the
/// fraction the rest of the app reads as "partly read", written when the
/// reader is left instead of on every pause.
@DataClassName('ReadingPositionEntity')
class ReadingPositions extends Table {
  IntColumn get chapterId =>
      integer().references(Chapters, #id, onDelete: KeyAction.cascade)();
  IntColumn get item => integer()();
  RealColumn get itemOffset => real()();

  @override
  Set<Column> get primaryKey => {chapterId};
}

/// Chapter download queue + status tracking.
@DataClassName('DownloadEntity')
class Downloads extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get chapterId => integer().unique().references(
    Chapters,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// `queued` / `downloading` / `done` / `failed` / `cancelled`.
  TextColumn get status => text()();

  TextColumn get localPath => text().nullable()();
  TextColumn get error => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get queuedAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

/// Generic key-value bag for app-wide settings that don't deserve a
/// dedicated column. Performance-critical settings (theme mode, font)
/// should prefer `shared_preferences` for sync access.
@DataClassName('AppSettingEntity')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Per-plugin settings store. Each plugin
/// declares its own schema on `module.exports.settings`; this table
/// just persists `(key → value)` pairs scoped by plugin id. Values are
/// stored as strings (JSON-encoded for non-strings) so the DB stays
/// flat. `pluginId` FKs to `plugins.id` with `ON DELETE CASCADE` so
/// uninstalling a plugin sweeps its settings automatically.
@DataClassName('PluginSettingEntity')
class PluginSettings extends Table {
  TextColumn get pluginId =>
      text().references(Plugins, #id, onDelete: KeyAction.cascade)();
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {pluginId, key};
}

// ─── Database ──────────────────────────────────────────────────────────

@DriftDatabase(
  tables: [
    Novels,
    Chapters,
    Plugins,
    PluginRepos,
    Categories,
    NovelCategories,
    HistoryEntries,
    Downloads,
    AppSettings,
    PluginSettings,
    ReadingPositions,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Production constructor — opens (lazily) the file-backed DB.
  AppDatabase() : super(openAppDatabaseConnection());

  /// Test constructor — pass `NativeDatabase.memory()` for unit tests.
  ///
  /// The executor is wrapped in a [DatabaseConnection] with
  /// `closeStreamsSynchronously: true` so Drift tears down a query stream
  /// the instant its last listener detaches, instead of deferring the
  /// close by one event-loop turn via `Timer.run`. That deferred timer is
  /// scheduled DURING `ProviderScope` disposal at widget-test teardown, so
  /// it was still pending when the framework ran its `!timersPending`
  /// invariant check — surfacing as "A Timer is still pending even after
  /// the widget tree was disposed" and, across a full suite, multi-minute
  /// hangs on Windows (novel_details / library / history / updates /
  /// downloads). Synchronous close removes the timer entirely. Production
  /// (`AppDatabase()`) keeps Drift's default deferred close, which de-dupes
  /// work for `StreamBuilder`-style reconnects. See drift's
  /// `DatabaseConnection` doc-comment, which recommends exactly this for
  /// "test setups that throw exceptions for timers persisting after tests".
  AppDatabase.forTesting(QueryExecutor executor)
    : super(DatabaseConnection(executor, closeStreamsSynchronously: true));

  /// `schemaVersion = 2` introduced the `plugin_settings` table in
  /// Phase 5b (2026-05-07). `schemaVersion = 3` added performance indexes
  /// on the hot query paths. `schemaVersion = 4` added
  /// `novels.dateAddedToLibrary` + `chapters.dateFetch` for the
  /// delta-based Updates feed. `schemaVersion = 5` added `novels.artist`
  /// (illustrator, shown on the novel header). `schemaVersion = 6` added
  /// `novels.chapterPrefs` (persisted per-novel chapter filter/sort/display).
  /// `schemaVersion = 7` added `novels.fetchInterval` + `novels.nextUpdate`
  /// (release-cadence estimation — see `fetch_interval.dart`).
  /// `schemaVersion = 8` added `reading_positions` (resume to the
  /// paragraph — see [ReadingPositions]).
  /// `schemaVersion = 9` added `plugin_repos.localizedNames` (a repository's
  /// name per app language).
  /// When changing the schema, bump this number AND add an `onUpgrade` step
  /// — real users' on-disk DBs need the migration path.
  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(pluginSettings);
      }
      if (from < 3) {
        await _createIndexes();
      }
      if (from < 4) {
        await m.addColumn(novels, novels.dateAddedToLibrary);
        await m.addColumn(chapters, chapters.dateFetch);
        // Backfill: existing library novels start tracking updates from
        // now. Existing chapters keep `dateFetch` NULL → treated as
        // backlog (never shown as updates), so the feed doesn't flood
        // with the whole pre-existing library on first launch.
        await (update(novels)..where((t) => t.inLibrary.equals(true))).write(
          NovelsCompanion(dateAddedToLibrary: Value(DateTime.now())),
        );
      }
      if (from < 5) {
        await m.addColumn(novels, novels.artist);
      }
      if (from < 6) {
        await m.addColumn(novels, novels.chapterPrefs);
      }
      if (from < 7) {
        await m.addColumn(novels, novels.fetchInterval);
        await m.addColumn(novels, novels.nextUpdate);
        // Deliberately NOT backfilled. Both stay null, which
        // `isDueForUpdate` reads as "always due" — so every existing
        // novel refreshes normally until its first refresh computes a
        // real estimate. Guessing one here would silently suppress
        // updates for novels we know nothing about yet.
      }
      if (from < 8) {
        // Empty to start with: until a chapter is read again, the reader
        // falls back to `chapters.scrollPosition`, as it always did.
        await m.createTable(readingPositions);
      }
      if (from < 9) {
        // Empty until the repository is next synced (or added): the
        // default `name` keeps showing meanwhile, as it always did.
        await m.addColumn(pluginRepos, pluginRepos.localizedNames);
      }
    },
    beforeOpen: (details) async {
      // Enforce foreign keys (off by default in SQLite, and PER
      // CONNECTION — this has to run on every open, including the
      // background worker's).
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Resets downloads orphaned by an app kill mid-fetch.
  ///
  /// A row stuck at `downloading` shows a permanent spinner, because the
  /// worker only ever picks up `queued` rows. Marking it `failed` lets
  /// the user see the interruption and retry.
  ///
  /// EXPLICIT, and not in `beforeOpen`, because `beforeOpen` runs on
  /// every connection to this file — and there is a second one now. The
  /// background library check opens its own `AppDatabase`, and while
  /// the app is in the foreground downloading, that open would have
  /// marked every LIVE download as "Interrupted (app closed during
  /// download)" out from under a worker that was still running.
  ///
  /// Gating on a timestamp instead was the obvious alternative and does
  /// not work: `queuedAt` is when the row was ENQUEUED, and a chapter
  /// deep in a long queue starts downloading hours later, so any
  /// staleness window wide enough to be safe is too wide to recover
  /// anything promptly.
  ///
  /// Call this once, from app startup only.
  Future<int> recoverInterruptedDownloads() async {
    return customUpdate(
      "UPDATE downloads SET status = 'failed', "
      "error = 'Interrupted (app closed during download)' "
      "WHERE status = 'downloading'",
      updates: {downloads},
    );
  }

  /// Performance indexes for the hot query paths. SQLite already creates
  /// implicit indexes for the unique keys (`{sourceId,url}`,
  /// `{novelId,url}`, `downloads.chapterId`); these cover the foreign-key
  /// and ORDER BY / WHERE columns the live streams scan on every write.
  /// `IF NOT EXISTS` makes this idempotent + safe to call from both
  /// `onCreate` and `onUpgrade`.
  Future<void> _createIndexes() async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_chapters_novel_order '
          'ON chapters (novel_id, source_order)',
      'CREATE INDEX IF NOT EXISTS idx_chapters_novel_read '
          'ON chapters (novel_id, is_read)',
      'CREATE INDEX IF NOT EXISTS idx_chapters_date_upload '
          'ON chapters (date_upload)',
      'CREATE INDEX IF NOT EXISTS idx_history_chapter '
          'ON history_entries (chapter_id)',
      'CREATE INDEX IF NOT EXISTS idx_history_read_at '
          'ON history_entries (read_at)',
      'CREATE INDEX IF NOT EXISTS idx_downloads_status '
          'ON downloads (status)',
      'CREATE INDEX IF NOT EXISTS idx_novels_in_library '
          'ON novels (in_library)',
    ];
    for (final sql in statements) {
      await customStatement(sql);
    }
  }
}
