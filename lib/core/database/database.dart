// AppDatabase — Drift schema for the entire app.
//
// All tables live in this file (Drift's canonical layout). Columns,
// constraints, and indexes follow ARCHITECTURE.md §4 verbatim. Schema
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
  TextColumn get coverUrl => text().nullable()();
  TextColumn get description => text().nullable()();

  /// BCP-47 language tag inherited from the source plugin (`ar`, `en`, …).
  TextColumn get language => text().nullable()();

  /// `ongoing` / `completed` / `hiatus` / `unknown`.
  TextColumn get status => text().nullable()();

  /// JSON-serialised `List<String>` of genre tags.
  TextColumn get genres => text().nullable()();

  BoolColumn get inLibrary => boolean().withDefault(const Constant(false))();
  DateTimeColumn get dateAdded => dateTime().nullable()();
  DateTimeColumn get lastUpdateCheck => dateTime().nullable()();

  /// Denormalised — keep updated when chapters change. See §4 / §11.
  IntColumn get unreadCount => integer().withDefault(const Constant(0))();
  IntColumn get lastReadChapterId => integer().nullable()();

  /// Future-proofing for image-based content; v1 reader stays text-only.
  BoolColumn get isManga => boolean().withDefault(const Constant(false))();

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
  /// double — see ARCHITECTURE.md §19.2. Stored as 0.0 until first read.
  RealColumn get scrollPosition => real().withDefault(const Constant(0.0))();

  DateTimeColumn get lastReadAt => dateTime().nullable()();

  /// Order returned by the source — preserve so chapter list doesn't
  /// re-sort after a refresh fetches more.
  IntColumn get sourceOrder => integer().nullable()();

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

/// Plugin repositories the user has added (decentralised model — §6).
@DataClassName('PluginRepoEntity')
class PluginRepos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().nullable()();
  TextColumn get url => text().unique()();
  DateTimeColumn get lastSyncedAt => dateTime().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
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

/// Per-plugin settings store — ARCHITECTURE.md §22. Each plugin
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
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Production constructor — opens (lazily) the file-backed DB.
  AppDatabase() : super(openAppDatabaseConnection());

  /// Test constructor — pass `NativeDatabase.memory()` for unit tests.
  AppDatabase.forTesting(super.executor);

  /// `schemaVersion = 2` introduced the `plugin_settings` table in
  /// Phase 5b (2026-05-07). When changing the schema, bump this number
  /// AND add an `onUpgrade` step — real users' on-disk DBs need the
  /// migration path.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(pluginSettings);
      }
    },
    beforeOpen: (details) async {
      // Enforce foreign keys (off by default in SQLite).
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
