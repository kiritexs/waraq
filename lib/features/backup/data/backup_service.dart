// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Backup / restore of the user's data.
//
// WHAT'S IN A BACKUP
// ------------------
// Everything the user would be upset to lose and cannot re-derive:
// their library, per-chapter reading state, categories, reading history,
// plugin repositories, which plugins were installed, app settings and
// per-plugin settings.
//
// WHAT'S DELIBERATELY OUT
// -----------------------
//   * Chapter bodies / downloaded files — gigabytes, and re-downloadable.
//     Relocating or exporting those is a separate feature; keeping them
//     out is what lets a data backup stay small enough to run daily.
//   * Covers + plugin icons — re-downloadable art, same reasoning.
//   * Plugin `jsCode` — large, and a restored copy would be a frozen,
//     possibly-stale fork of the real plugin. We back up the manifest
//     coordinates (id / version / repoUrl) so a restore can tell the user
//     exactly what to reinstall, from the source of truth.
//   * Cookies, including Cloudflare `cf_clearance` — these are LIVE
//     SESSION CREDENTIALS. Writing them into a plaintext file the user
//     copies to cloud storage would be a credential leak, so the backup
//     format has no place to put them by construction.
//
// FORMAT
// ------
// A ZIP (the `archive` dependency is already present) containing a single
// `backup.json`. ZIP rather than bare gzipped JSON because it is
// extensible: covers or other blobs can be added as extra entries later
// without a format break, and it stays inspectable with any unzip tool.
//
// RESTORE IDENTITY
// ----------------
// Row ids are autoincrement and meaningless across devices, so nothing is
// keyed by id. Restore merges on the NATURAL keys the schema already
// enforces as unique: novels `(sourceId, url)`, chapters `(novelId, url)`,
// repos `url`, settings `key`, plugin settings `(pluginId, key)`.
// Chapters nest inside their novel in the JSON, so no id mapping is ever
// needed. Merging is additive and never deletes the user's existing data.

import 'dart:convert';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../plugin_repos/data/repo_names.dart';

/// Bumped only on a BREAKING change to the JSON shape. Restore refuses a
/// backup newer than it understands rather than silently dropping fields.
const int kBackupFormatVersion = 1;

/// Settings that are about THIS DEVICE and must never travel in a
/// backup.
///
/// `storage_root` is the one that matters. It is an ordinary row in the
/// settings table — a filesystem path on desktop, a SAF tree URI on
/// Android — and the export took the whole table with no filter while
/// restore wrote every key straight back. So restoring a backup made on
/// another device repointed this device's storage at somewhere that
/// does not exist, `scan()` returned nothing, and the reindex's prune
/// concluded every downloaded file was gone and deleted the entire
/// download index.
///
/// A backup describes a LIBRARY, not a device.
/// Settings that describe THIS DEVICE and must not travel in a backup.
///
/// `storage_root` names a folder that exists on one device (an Android
/// tree URI restored onto a desktop points at nothing).
///
/// `sources_failing` is a VERDICT, not a preference: "every library
/// novel on this source failed during the last sweep on this device".
/// Restored, it imports a judgement that may be weeks old, about a
/// network that is not this one — so a source that answers perfectly
/// well arrives already wearing a "not responding" badge, and only a
/// full library sweep that happens to cover that source can clear it.
const Set<String> kDeviceLocalSettingKeys = {
  'storage_root',
  'sources_failing',
  // A record of what THIS device installed, keyed to the exact bytes on
  // it. Backups deliberately carry no `jsCode`, so a restored trust map
  // describes code that is not here — and restoring onto a device that
  // already has that plugin OVERWRITES its record with the other
  // device's hash, after which `isTrusted` fails and the source refuses
  // to run. `backfillExisting` cannot repair it: the key is present, it
  // is simply wrong.
  'plugin_trusted_versions',
  // "When did this device last scan its download folder." Restored, it
  // reads as "recently", and `reindexIfStale` then skips the scan for a
  // whole interval — suppressing the exact recovery a fresh restore
  // needs to re-attach downloaded files.
  'downloads_last_reindex_at',
  // The watermark that decides which chapters are NEW. Imported from
  // another device it is measured against a sweep that never happened
  // here.
  'updates_last_refreshed_at',
  'updates_previous_refreshed_at',
  // What was seen on THIS device's Updates tab — restored elsewhere it
  // would hide (or resurrect) that device's badge.
  'updates_seen_at',
  // Whether the app locks depends on whether THIS device can
  // authenticate. The settings screen only offers the toggle when it
  // can; a restore bypasses that check entirely, and the gate fails
  // closed — so a backup from a phone with a fingerprint would lock the
  // user out of a device that has no enrolled credential, permanently.
  'security_app_lock_mode',
  // "This device has been through first-run setup." Restore is the FIRST
  // step of that setup, and the gate watches this key LIVE — so a backup
  // from a device that had finished setup ENDED THE SETUP IT WAS BEING
  // RESTORED INSIDE. The gate swapped the flow out for the app the
  // instant the row landed, skipping language, theme, notifications,
  // sources and — the one that actually breaks things — STORAGE. On
  // Android nothing can be written until that folder grant exists, so
  // the user arrived in an app whose downloads failed silently until
  // they found the setting on their own.
  'onboarding_done',
  // An autoincrement `categories.id`. This file's own header says row
  // ids are meaningless across devices, and this is one stored in a
  // settings row. The library falls back to the first tab when the id is
  // unknown, so nothing breaks today — but it silently starts selecting
  // a DIFFERENT category the moment this device's autoincrement reaches
  // that number.
  'library_category_id',
  // The same autoincrement ids, as include/exclude sets: restored
  // elsewhere they would quietly scope updates and downloads to whichever
  // categories happen to get those numbers on this device.
  'library_update_categories',
  'download_new_categories',
  // Runtime state of THIS device's library update: who is running one
  // (a restored lease would block updates until it went stale), and what
  // failed on its last run here.
  'library_update_lease',
  'library_update_errors',
  // Novel ids — autoincrement, so on another device they name other novels.
  'library_update_errors_dismissed',
  // Both mean "hide anything I have not downloaded". Restored onto a
  // device with no downloads yet, a restore that just reported "412
  // novels" opens on an empty library — the same "it looks like the
  // restore lost everything" failure `storage_root` used to cause.
  'library_downloaded_filter',
  'downloaded_only_mode',
};

/// Name of the JSON entry inside the ZIP.
const String kBackupEntryName = 'backup.json';

/// File extension for a Waraq backup.
const String kBackupExtension = 'waraq';

/// Outcome of a restore — drives the summary shown to the user.
class RestoreSummary {
  const RestoreSummary({
    required this.novels,
    required this.chapters,
    required this.categories,
    required this.history,
    required this.repos,
    required this.settings,
    required this.missingPlugins,
  });

  final int novels;
  final int chapters;
  final int categories;
  final int history;
  final int repos;
  final int settings;

  /// Plugin ids referenced by the backup that aren't installed here — the
  /// user needs to reinstall these for the restored novels to be readable.
  final List<String> missingPlugins;
}

/// Thrown when a file isn't a Waraq backup, or is a newer format.
class BackupFormatException implements Exception {
  BackupFormatException(this.message);
  final String message;
  @override
  String toString() => 'BackupFormatException: $message';
}

class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  // ─── Export ────────────────────────────────────────────────────────

  /// Serialises the user's data to a `.waraq` ZIP and returns its bytes.
  Future<List<int>> exportToBytes() async {
    final json = await buildBackupJson();
    final encoded = utf8.encode(jsonEncode(json));
    final archive = Archive()
      ..addFile(ArchiveFile(kBackupEntryName, encoded.length, encoded));
    final zip = ZipEncoder().encode(archive);
    if (zip == null) {
      throw BackupFormatException('Could not encode the backup archive');
    }
    return zip;
  }

  /// The backup document as a plain JSON map. Split out from
  /// [exportToBytes] so tests can assert the content without unzipping.
  Future<Map<String, dynamic>> buildBackupJson() async {
    final novels = await _db.select(_db.novels).get();
    final chapters = await _db.select(_db.chapters).get();
    final categories = await _db.select(_db.categories).get();
    final novelCategories = await _db.select(_db.novelCategories).get();
    final history = await _db.select(_db.historyEntries).get();
    final repos = await _db.select(_db.pluginRepos).get();
    final plugins = await _db.select(_db.plugins).get();
    final settings = await _db.select(_db.appSettings).get();
    final pluginSettings = await _db.select(_db.pluginSettings).get();

    // Group by owner so the JSON needs no id references.
    final chaptersByNovel = <int, List<ChapterEntity>>{};
    for (final c in chapters) {
      chaptersByNovel.putIfAbsent(c.novelId, () => []).add(c);
    }
    final categoryNameById = {for (final c in categories) c.id: c.name};
    final categoriesByNovel = <int, List<String>>{};
    for (final link in novelCategories) {
      final name = categoryNameById[link.categoryId];
      if (name != null) {
        categoriesByNovel.putIfAbsent(link.novelId, () => []).add(name);
      }
    }
    // History keyed by (novel natural key + chapter url) — see the header.
    final novelById = {for (final n in novels) n.id: n};
    final chapterById = {for (final c in chapters) c.id: c};

    return {
      'formatVersion': kBackupFormatVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'schemaVersion': _db.schemaVersion,
      'novels': [
        for (final n in novels)
          {
            'sourceId': n.sourceId,
            'url': n.url,
            'title': n.title,
            'author': n.author,
            'artist': n.artist,
            'coverUrl': n.coverUrl,
            'description': n.description,
            'language': n.language,
            'status': n.status,
            'genres': n.genres,
            'inLibrary': n.inLibrary,
            'dateAdded': n.dateAdded?.toIso8601String(),
            'dateAddedToLibrary': n.dateAddedToLibrary?.toIso8601String(),
            'lastUpdateCheck': n.lastUpdateCheck?.toIso8601String(),
            'isManga': n.isManga,
            'chapterPrefs': n.chapterPrefs,
            'categories': categoriesByNovel[n.id] ?? const <String>[],
            'chapters': [
              for (final c in chaptersByNovel[n.id] ?? const <ChapterEntity>[])
                {
                  'url': c.url,
                  'name': c.name,
                  'chapterNumber': c.chapterNumber,
                  'dateUpload': c.dateUpload?.toIso8601String(),
                  'isRead': c.isRead,
                  'isBookmarked': c.isBookmarked,
                  'scrollPosition': c.scrollPosition,
                  'lastReadAt': c.lastReadAt?.toIso8601String(),
                  'sourceOrder': c.sourceOrder,
                  'dateFetch': c.dateFetch?.toIso8601String(),
                },
            ],
          },
      ],
      'categories': [
        for (final c in categories) {'name': c.name, 'sortOrder': c.sortOrder},
      ],
      'history': [
        for (final h in history)
          if (chapterById[h.chapterId] != null &&
              novelById[chapterById[h.chapterId]!.novelId] != null)
            {
              'sourceId':
                  novelById[chapterById[h.chapterId]!.novelId]!.sourceId,
              'novelUrl': novelById[chapterById[h.chapterId]!.novelId]!.url,
              'chapterUrl': chapterById[h.chapterId]!.url,
              'readAt': h.readAt.toIso8601String(),
              'readingDurationMs': h.readingDurationMs,
            },
      ],
      'repos': [
        for (final r in repos)
          {
            'name': r.name,
            'url': r.url,
            'enabled': r.enabled,
            // Per-language names, only when the repository gave some.
            if (decodeRepoNames(r.localizedNames) case final names
                when names.isNotEmpty)
              'names': names,
          },
      ],
      // Manifest coordinates only — never `jsCode`. See the header.
      'plugins': [
        for (final p in plugins)
          {
            'id': p.id,
            'name': p.name,
            'language': p.language,
            'version': p.version,
            'repoUrl': p.repoUrl,
            'isNsfw': p.isNsfw,
            'enabled': p.enabled,
          },
      ],
      'settings': {
        for (final s in settings)
          if (!kDeviceLocalSettingKeys.contains(s.key)) s.key: s.value,
      },
      'pluginSettings': {
        for (final ps in pluginSettings)
          ps.pluginId: {
            for (final other in pluginSettings)
              if (other.pluginId == ps.pluginId) other.key: other.value,
          },
      },
    };
  }

  // ─── Import ────────────────────────────────────────────────────────

  /// Reads a `.waraq` ZIP and merges it into the database.
  ///
  /// [restoreSettings] is opt-out so a user can move their library to a
  /// device without also overwriting that device's theme / reader prefs.
  Future<RestoreSummary> restoreFromBytes(
    List<int> bytes, {
    bool restoreSettings = true,
  }) async {
    // Off the UI isolate. Inflating the zip and parsing the JSON are
    // both synchronous and both scale with the library — on a big backup
    // they block long enough to freeze the restore spinner mid-frame,
    // which reads as a hang rather than as work.
    final json = await Isolate.run(() => _decodeBackup(bytes));
    return restoreFromJson(json, restoreSettings: restoreSettings);
  }

  /// Merge entry point. Split out from [restoreFromBytes] so tests can
  /// exercise the merge without zipping.
  Future<RestoreSummary> restoreFromJson(
    Map<String, dynamic> json, {
    bool restoreSettings = true,
  }) async {
    // A file that carries none of our top-level keys is not a backup,
    // and treating it as an empty one is the worst answer: the restore
    // "succeeds", reports zero of everything, and the user is left
    // wondering whether their library was just wiped. Say what happened
    // instead.
    const known = ['formatVersion', 'novels', 'categories', 'history', 'repos'];
    if (!known.any(json.containsKey)) {
      throw BackupFormatException(
        "This file doesn't look like a Waraq backup.",
      );
    }
    final version = (json['formatVersion'] as num?)?.toInt() ?? 0;
    if (version > kBackupFormatVersion) {
      throw BackupFormatException(
        'This backup was made by a newer version of the app '
        '(format $version, this build understands $kBackupFormatVersion). '
        'Update the app and try again.',
      );
    }

    var novelCount = 0;
    var chapterCount = 0;
    var categoryCount = 0;
    var historyCount = 0;
    var repoCount = 0;
    var settingCount = 0;

    // One transaction: a half-applied restore is worse than none.
    await _db.transaction(() async {
      // ── Categories (by name) ──
      //
      // Everything below reads what already exists in ONE query per
      // table and writes through `batch`, rather than a select-then-write
      // per row. That is not premature tuning. The database moved onto a
      // background isolate in 02a0706, so every `await` in here is an
      // isolate round-trip; row-by-row this issued roughly three per
      // chapter — tens of thousands of them for a real library — which
      // saturated the UI isolate's event loop. The spinner froze and the
      // restore ran for minutes. Measured at 22,500 chapters on desktop:
      // 19.6 s row-by-row, and a phone is several times slower again.
      final categoryIdByName = <String, int>{};
      for (final c in await _db.select(_db.categories).get()) {
        categoryIdByName[c.name] = c.id;
      }
      for (final raw in (json['categories'] as List? ?? const [])) {
        // A single malformed entry skips itself. Aborting the
        // whole restore over one bad row would lose everything
        // else in a file the user may have no other copy of —
        // and skipping is still deterministic, so it is not the
        // half-applied restore the transaction exists to prevent.
        if (raw is! Map<String, dynamic>) continue;
        final m = raw;
        final name = m['name'] as String?;
        if (name == null || name.isEmpty) continue;
        if (categoryIdByName.containsKey(name)) continue;
        // One at a time, because we need the generated id back — and a
        // library has a handful of categories, not thousands.
        categoryIdByName[name] = await _db
            .into(_db.categories)
            .insert(
              CategoriesCompanion.insert(
                name: name,
                sortOrder: Value((m['sortOrder'] as num?)?.toInt() ?? 0),
              ),
            );
        categoryCount++;
      }

      // ── Novels + their chapters ──
      // novelId lookup for the history pass, keyed by (sourceId, url).
      final novelIdByKey = <String, int>{};
      final existingNovelByKey = <String, NovelEntity>{
        for (final n in await _db.select(_db.novels).get())
          '${n.sourceId}\u0000${n.url}': n,
      };
      for (final raw in (json['novels'] as List? ?? const [])) {
        // A single malformed entry skips itself. Aborting the
        // whole restore over one bad row would lose everything
        // else in a file the user may have no other copy of —
        // and skipping is still deterministic, so it is not the
        // half-applied restore the transaction exists to prevent.
        if (raw is! Map<String, dynamic>) continue;
        final m = raw;
        final sourceId = m['sourceId'] as String?;
        final url = m['url'] as String?;
        if (sourceId == null || url == null) continue;

        final key = '$sourceId\u0000$url';
        final existing = existingNovelByKey[key];
        // `novelIdByKey` is consulted first so a backup listing the same
        // novel twice reuses the row the first pass inserted — which is
        // what the old per-row SELECT did implicitly.
        // ACCEPTED DIFFERENCE, same class as `seenUrls` below:
        // `existingNovelByKey` is a snapshot taken before this loop, so a
        // novel listed TWICE in one file no longer ORs `inLibrary` with
        // its own first pass. Unreachable from a backup this app wrote.
        var novelId = novelIdByKey[key];
        if (novelId == null) {
          if (existing == null) {
            novelId = await _db
                .into(_db.novels)
                .insert(
                  NovelsCompanion.insert(
                    sourceId: sourceId,
                    url: url,
                    title: (m['title'] as String?) ?? url,
                  ),
                );
            novelCount++;
          } else {
            novelId = existing.id;
          }
          novelIdByKey[key] = novelId;
        }
        final resolvedNovelId = novelId;
        final inLibrary =
            (m['inLibrary'] as bool? ?? false) ||
            (existing?.inLibrary ?? false);

        await (_db.update(
          _db.novels,
        )..where((t) => t.id.equals(resolvedNovelId))).write(
          NovelsCompanion(
            title: Value((m['title'] as String?) ?? url),
            author: Value(m['author'] as String?),
            artist: Value(m['artist'] as String?),
            coverUrl: Value(m['coverUrl'] as String?),
            description: Value(m['description'] as String?),
            language: Value(m['language'] as String?),
            status: Value(m['status'] as String?),
            genres: Value(m['genres'] as String?),
            // OR-merge: a novel already in this device's library stays
            // in it even if the backup predates the add.
            inLibrary: Value(inLibrary),
            dateAdded: Value(existing?.dateAdded ?? _date(m['dateAdded'])),
            dateAddedToLibrary: Value(
              _mergedDateAddedToLibrary(
                existing: existing,
                backup: _date(m['dateAddedToLibrary']),
                inLibrary: inLibrary,
              ),
            ),
            lastUpdateCheck: Value(_date(m['lastUpdateCheck'])),
            isManga: Value(m['isManga'] as bool? ?? false),
            chapterPrefs: Value(m['chapterPrefs'] as String?),
          ),
        );

        // Category links.
        for (final name in (m['categories'] as List? ?? const [])) {
          final catId = categoryIdByName[name as String];
          if (catId == null) continue;
          await _db
              .into(_db.novelCategories)
              .insert(
                NovelCategoriesCompanion.insert(
                  novelId: resolvedNovelId,
                  categoryId: catId,
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }

        // Chapters, keyed by (novelId, url). One read of what this novel
        // already has, then one batch — two round-trips for the whole
        // chapter list instead of three per chapter.
        final rawChapters = [
          for (final rawCh in (m['chapters'] as List? ?? const []))
            // One bad chapter must not cost the user the novel it belongs
            // to, let alone the rest of the library.
            if (rawCh is Map<String, dynamic> && rawCh['url'] is String) rawCh,
        ];
        if (rawChapters.isEmpty) continue;

        final chapterByUrl = <String, ChapterEntity>{
          for (final c in await (_db.select(
            _db.chapters,
          )..where((t) => t.novelId.equals(resolvedNovelId))).get())
            c.url: c,
        };
        final seenUrls = <String>{};

        await _db.batch((b) {
          for (final c in rawChapters) {
            final chUrl = c['url'] as String;
            // A backup listing the same chapter twice would otherwise
            // queue two INSERTs in one batch and trip the (novelId, url)
            // unique key. The old code could not hit this, because its
            // SELECT saw the first insert.
            // ACCEPTED DIFFERENCE: the old row-by-row code re-SELECTed
            // and so MERGED a repeated chapter's state; this drops the
            // later copy. Our own exporter cannot emit one — chapters
            // are unique on (novelId, url) — so this only differs for a
            // hand-edited file, and merging would mean carrying a
            // pending companion just for that case.
            if (!seenUrls.add(chUrl)) continue;
            final existingCh = chapterByUrl[chUrl];
            // Reading state is OR-merged so restoring an OLDER backup can
            // never un-read a chapter you've since finished. The same rule
            // for when it was read: the later time wins.
            //
            // `sourceOrder` and `dateFetch` keep this device's value when
            // it has one. The first is the source's CURRENT order, and an
            // old backup's would reshuffle the chapter list. The second is
            // when this device first saw the chapter, and the Updates feed
            // is built from it: a backup's would move chapters in or out
            // of a feed the user has already seen.
            final values = ChaptersCompanion(
              name: Value((c['name'] as String?) ?? chUrl),
              chapterNumber: Value((c['chapterNumber'] as num?)?.toDouble()),
              dateUpload: Value(_date(c['dateUpload'])),
              isRead: Value(
                (c['isRead'] as bool? ?? false) ||
                    (existingCh?.isRead ?? false),
              ),
              isBookmarked: Value(
                (c['isBookmarked'] as bool? ?? false) ||
                    (existingCh?.isBookmarked ?? false),
              ),
              scrollPosition: Value(
                ((c['scrollPosition'] as num?)?.toDouble() ?? 0) >
                        (existingCh?.scrollPosition ?? 0)
                    ? (c['scrollPosition'] as num).toDouble()
                    : (existingCh?.scrollPosition ?? 0),
              ),
              lastReadAt: Value(
                _later(existingCh?.lastReadAt, _date(c['lastReadAt'])),
              ),
              sourceOrder: Value(
                existingCh?.sourceOrder ?? (c['sourceOrder'] as num?)?.toInt(),
              ),
              dateFetch: Value(existingCh?.dateFetch ?? _date(c['dateFetch'])),
            );
            if (existingCh == null) {
              b.insert(
                _db.chapters,
                values.copyWith(
                  novelId: Value(resolvedNovelId),
                  url: Value(chUrl),
                ),
              );
              chapterCount++;
            } else {
              b.update(
                _db.chapters,
                values,
                where: (t) => t.id.equals(existingCh.id),
              );
            }
          }
        });
      }

      // ── History ──
      // Same shape as the chapters above: resolve every chapter id and
      // every existing entry in two queries, then write once. Per entry
      // this used to be two SELECTs and an INSERT.
      final rawHistory = [
        // A single malformed entry skips itself, as everywhere else here.
        for (final raw in (json['history'] as List? ?? const []))
          if (raw is Map<String, dynamic>) raw,
      ];
      if (rawHistory.isNotEmpty && novelIdByKey.isNotEmpty) {
        final novelIds = novelIdByKey.values.toSet().toList();
        final chapterIdByKey = <String, int>{
          for (final c in await (_db.select(
            _db.chapters,
          )..where((t) => t.novelId.isIn(novelIds))).get())
            '${c.novelId}\u0000${c.url}': c.id,
        };
        // Drift stores DateTime as unix SECONDS, so `readAt.equals(...)`
        // — what the old dupe check ran — compared at second
        // granularity. Key on seconds to match it exactly.
        final seen = <String>{
          for (final h in await _db.select(_db.historyEntries).get())
            '${h.chapterId}\u0000${h.readAt.millisecondsSinceEpoch ~/ 1000}',
        };

        await _db.batch((b) {
          for (final m in rawHistory) {
            final novelId =
                novelIdByKey['${m['sourceId']}\u0000${m['novelUrl']}'];
            final chUrl = m['chapterUrl'] as String?;
            final readAt = _date(m['readAt']);
            if (novelId == null || chUrl == null || readAt == null) continue;
            final chapterId = chapterIdByKey['$novelId\u0000$chUrl'];
            if (chapterId == null) continue;
            // Skip an entry we already have for the same chapter +
            // instant. `seen` grows as we go, so a backup carrying the
            // same read twice still lands once.
            final dupeKey =
                '$chapterId\u0000${readAt.millisecondsSinceEpoch ~/ 1000}';
            if (!seen.add(dupeKey)) continue;
            b.insert(
              _db.historyEntries,
              HistoryEntriesCompanion.insert(
                chapterId: chapterId,
                readAt: readAt,
                readingDurationMs: Value(
                  (m['readingDurationMs'] as num?)?.toInt(),
                ),
              ),
            );
            historyCount++;
          }
        });
      }

      // ── Plugin repositories (by url) ──
      for (final raw in (json['repos'] as List? ?? const [])) {
        // A single malformed entry skips itself. Aborting the
        // whole restore over one bad row would lose everything
        // else in a file the user may have no other copy of —
        // and skipping is still deterministic, so it is not the
        // half-applied restore the transaction exists to prevent.
        if (raw is! Map<String, dynamic>) continue;
        final m = raw;
        final url = m['url'] as String?;
        if (url == null || url.isEmpty) continue;
        final existing = await (_db.select(
          _db.pluginRepos,
        )..where((t) => t.url.equals(url))).getSingleOrNull();
        if (existing != null) continue;
        await _db
            .into(_db.pluginRepos)
            .insert(
              PluginReposCompanion.insert(
                url: url,
                name: Value(m['name'] as String?),
                // Optional: absent from older backups, and refilled by the
                // next sync either way.
                localizedNames: Value(
                  encodeRepoNames(parseRepoNames(m['names'])),
                ),
                enabled: Value(m['enabled'] as bool? ?? true),
              ),
            );
        repoCount++;
      }

      // ── Settings ──
      if (restoreSettings) {
        final settings = json['settings'] as Map<String, dynamic>? ?? const {};
        for (final e in settings.entries) {
          // Filtered on the way IN as well as the way out: backups
          // written before this filter existed still carry the key, and
          // those are exactly the files most likely to be restored onto
          // a different device.
          if (kDeviceLocalSettingKeys.contains(e.key)) continue;
          await _db
              .into(_db.appSettings)
              .insertOnConflictUpdate(
                AppSettingsCompanion.insert(key: e.key, value: '${e.value}'),
              );
          settingCount++;
        }
        // Per-plugin settings only apply to plugins that exist here; the
        // FK would reject the rest.
        final byPlugin =
            json['pluginSettings'] as Map<String, dynamic>? ?? const {};
        for (final entry in byPlugin.entries) {
          final installed = await (_db.select(
            _db.plugins,
          )..where((t) => t.id.equals(entry.key))).getSingleOrNull();
          if (installed == null) continue;
          final values = entry.value as Map<String, dynamic>? ?? const {};
          for (final kv in values.entries) {
            await _db
                .into(_db.pluginSettings)
                .insertOnConflictUpdate(
                  PluginSettingsCompanion.insert(
                    pluginId: entry.key,
                    key: kv.key,
                    value: '${kv.value}',
                  ),
                );
          }
        }
      }
    });

    // Which plugins does this backup's library need that aren't here?
    final installed = {
      for (final p in await _db.select(_db.plugins).get()) p.id,
    };
    final needed = <String>{
      // Same tolerance as the restore loop itself. This runs AFTER the
      // transaction has committed, so a cast throwing here would report
      // a restore that actually succeeded as a failure.
      for (final raw in (json['novels'] as List? ?? const []))
        if (raw is Map<String, dynamic> && raw['sourceId'] is String)
          raw['sourceId'] as String,
    };
    final missing = needed.difference(installed).toList()..sort();

    return RestoreSummary(
      novels: novelCount,
      chapters: chapterCount,
      categories: categoryCount,
      history: historyCount,
      repos: repoCount,
      settings: settingCount,
      missingPlugins: missing,
    );
  }

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;

  static DateTime? _later(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return b.isAfter(a) ? b : a;
  }

  /// When the novel joined the library, after a restore.
  ///
  /// The Updates feed shows chapters first seen AFTER this date, and a
  /// NULL date fails that comparison, so a library novel without one is
  /// hidden from Updates for good. Writing the backup's value straight
  /// over this device's did exactly that whenever the backup had none.
  ///
  /// This device's date wins while the novel is in its library: it is
  /// what the feed the user already sees was built from. Otherwise the
  /// backup's. A novel that ends up in the library with neither is dated
  /// now, which is what the schema migration that introduced the column
  /// did for every library novel.
  static DateTime? _mergedDateAddedToLibrary({
    required NovelEntity? existing,
    required DateTime? backup,
    required bool inLibrary,
  }) {
    final mine = (existing?.inLibrary ?? false)
        ? existing?.dateAddedToLibrary
        : null;
    final merged = mine ?? backup ?? existing?.dateAddedToLibrary;
    if (merged == null && inLibrary) return DateTime.now();
    return merged;
  }
}

/// Unzips a backup and parses its JSON. Top-level so it can run in the
/// isolate [BackupService.restoreFromBytes] spawns.
///
/// [BackupFormatException] carries only a String, so it crosses the
/// isolate boundary intact and the caller's error handling is unchanged.
Map<String, dynamic> _decodeBackup(List<int> bytes) {
  try {
    final archive = ZipDecoder().decodeBytes(bytes);
    final entry = archive.files.firstWhere(
      (f) => f.name == kBackupEntryName,
      orElse: () => throw BackupFormatException(
        'Not a Waraq backup — no $kBackupEntryName inside',
      ),
    );
    return jsonDecode(utf8.decode(entry.content as List<int>))
        as Map<String, dynamic>;
  } on BackupFormatException {
    rethrow;
  } catch (e) {
    throw BackupFormatException('Could not read this backup file ($e)');
  }
}

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(ref.watch(databaseProvider)),
);
