// Plugin repository system — Phase 5a MVP.
//
// Responsibilities:
//   1. Validate + persist `plugin_repos` rows when a user adds a URL.
//   2. Re-fetch a repo's `index.min.json` on Sync-now and bump
//      `lastSyncedAt`.
//   3. Aggregate the plugin entries advertised by every enabled repo
//      into a single "Available" list the Browse → Extensions tab
//      renders.
//   4. Install one of those entries: HTTP-GET the `plugin.js`, sha256-
//      verify against the manifest's `checksum`, then delegate to the
//      existing `PluginInstaller.install` to persist into `plugins`.
//
// Out of scope for this MVP (deferred to later 5.x iterations):
//   - Update detection (compare advertised `version` vs installed)
//   - NSFW filter on the Available list
//   - Filter by language
//   - In-memory manifest cache (currently re-fetches every call —
//     acceptable for small `index.min.json` files, revisit at scale)

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/network/guarded_fetch.dart';
import '../../../core/network/url_guard.dart';
import '../../../core/plugins/plugin_installer.dart';

/// One plugin entry as advertised by an `index.min.json` manifest.
/// Mirrors `ARCHITECTURE.md §20.6`.
class RepoManifestEntry {
  const RepoManifestEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.language,
    required this.codeUrl,
    required this.checksum,
    this.iconUrl,
    this.nsfw = false,
    this.minAppVersion = '0.0.0',
    this.description,
  });

  factory RepoManifestEntry.fromJson(Map<String, dynamic> json) {
    return RepoManifestEntry(
      id: json['id'] as String,
      name: json['name'] as String,
      version: json['version'] as String,
      language: json['language'] as String,
      iconUrl: json['iconUrl'] as String?,
      codeUrl: json['codeUrl'] as String,
      checksum: json['checksum'] as String,
      nsfw: json['nsfw'] as bool? ?? false,
      minAppVersion: json['minAppVersion'] as String? ?? '0.0.0',
      description: json['description'] as String?,
    );
  }

  final String id;
  final String name;
  final String version;
  final String language;
  final String? iconUrl;

  /// Path or absolute URL to the `plugin.js` blob.
  final String codeUrl;

  /// Expected sha256 of `plugin.js` as a `"sha256:hex"` string.
  final String checksum;
  final bool nsfw;
  final String minAppVersion;
  final String? description;
}

/// Top-level shape of `index.min.json`.
class RepoManifest {
  const RepoManifest({
    required this.name,
    required this.maintainer,
    required this.plugins,
  });

  factory RepoManifest.fromJson(
    Map<String, dynamic> json, {
    required String fallbackName,
  }) {
    final repo = (json['repo'] as Map?)?.cast<String, dynamic>() ?? const {};
    final plugins =
        (json['plugins'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    return RepoManifest(
      name: (repo['name'] as String?) ?? fallbackName,
      maintainer: repo['maintainer'] as String?,
      plugins: plugins.map(RepoManifestEntry.fromJson).toList(growable: false),
    );
  }

  final String name;
  final String? maintainer;
  final List<RepoManifestEntry> plugins;
}

/// A plugin offered for install — the manifest entry plus the repo it
/// came from, so the UI can show provenance + the install flow can
/// resolve relative `codeUrl`s.
class AvailablePlugin {
  const AvailablePlugin({
    required this.entry,
    required this.repoId,
    required this.repoUrl,
    required this.repoName,
  });

  final RepoManifestEntry entry;
  final int repoId;

  /// The URL the user originally pasted — used as the base for
  /// resolving the entry's relative `codeUrl` / `iconUrl`.
  final String repoUrl;
  final String repoName;

  /// The entry's icon resolved to an absolute URL against [repoUrl], or
  /// null when the entry declares no icon. Mirrors how the install flow
  /// resolves a relative `iconUrl` before storing it as `Plugin.iconPath`.
  String? get resolvedIconUrl {
    final icon = entry.iconUrl;
    if (icon == null || icon.isEmpty) return null;
    if (icon.startsWith('http://') || icon.startsWith('https://')) return icon;
    return Uri.parse(repoUrl).resolve(icon).toString();
  }
}

/// Thrown by [PluginRepoService.addRepo] when the URL fetch returns
/// something that doesn't parse as a valid manifest. Wraps the
/// underlying cause for debugging.
class PluginRepoInvalidException implements Exception {
  PluginRepoInvalidException(this.url, this.cause);
  final String url;
  final Object cause;
  @override
  String toString() => 'PluginRepoInvalidException($url): $cause';
}

/// CRUD + sync + install operations against the plugin-repository
/// system. Stateless — wraps the [AppDatabase], [Dio], and the
/// existing [PluginInstaller].
class PluginRepoService {
  PluginRepoService({
    required AppDatabase db,
    required Dio dio,
    required PluginInstaller installer,
  }) : _db = db,
       _dio = dio,
       _installer = installer;

  final AppDatabase _db;
  final Dio _dio;
  final PluginInstaller _installer;

  // ─── Repo lifecycle ────────────────────────────────────────────────

  /// Fetches + validates the manifest at [url], then upserts the
  /// `plugin_repos` row. Throws [PluginRepoInvalidException] when the
  /// URL doesn't return a parseable manifest. URLs are unique — adding
  /// the same URL twice bumps `lastSyncedAt` on the existing row.
  Future<void> addRepo(String url) async {
    if (!_isHttpUrl(url)) {
      throw PluginRepoInvalidException(
        url,
        const FormatException('Repo URL must be http(s)'),
      );
    }
    final manifest = await _fetchManifest(url);
    await _db
        .into(_db.pluginRepos)
        .insertOnConflictUpdate(
          PluginReposCompanion.insert(
            name: Value(manifest.name),
            url: url,
            lastSyncedAt: Value(DateTime.now()),
          ),
        );
  }

  /// Re-fetches the manifest for the given repo id and bumps
  /// `lastSyncedAt`. Throws if the fetch fails — UI surfaces a
  /// snackbar in that case so the cached manifest stays in place.
  Future<void> syncRepo(int repoId) async {
    final repo =
        await (_db.select(_db.pluginRepos)
              ..where((t) => t.id.equals(repoId))
              ..limit(1))
            .getSingle();
    final manifest = await _fetchManifest(repo.url);
    await (_db.update(
      _db.pluginRepos,
    )..where((t) => t.id.equals(repoId))).write(
      PluginReposCompanion(
        name: Value(manifest.name),
        lastSyncedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Deletes a repo row. Installed plugins are NOT removed — they stay
  /// in `plugins` and just stop receiving updates from this URL.
  Future<void> removeRepo(int repoId) async {
    await (_db.delete(_db.pluginRepos)..where((t) => t.id.equals(repoId))).go();
  }

  Stream<List<PluginRepoEntity>> watchRepos() {
    return (_db.select(
      _db.pluginRepos,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();
  }

  // ─── Available plugins ─────────────────────────────────────────────

  /// Fetches every enabled repo's manifest in parallel and flattens
  /// the entries into a single list. Repos that fail to respond are
  /// silently skipped — one bad URL shouldn't blank out the section.
  Future<List<AvailablePlugin>> listAvailable() async {
    final repos = await (_db.select(
      _db.pluginRepos,
    )..where((t) => t.enabled.equals(true))).get();
    // Collected PER REPO and flattened in repo order afterwards, not
    // appended to one shared list as each responds. Appending made the
    // Available list's order depend on which server answered first, so
    // the same two repos rendered in a different order on consecutive
    // opens and rows moved under the user's finger mid-scroll.
    final perRepo = List<List<AvailablePlugin>>.filled(repos.length, const []);
    await Future.wait(
      repos.indexed.map((pair) async {
        final (index, repo) = pair;
        try {
          final manifest = await _fetchManifest(repo.url);
          perRepo[index] = [
            for (final entry in manifest.plugins)
              AvailablePlugin(
                entry: entry,
                repoId: repo.id,
                repoUrl: repo.url,
                repoName: manifest.name,
              ),
          ];
        } catch (_) {
          // Silent — UI rendering doesn't need to know which repo
          // failed. The user can still tap Sync-now to surface the
          // error explicitly on that row.
        }
      }),
    );
    return [for (final list in perRepo) ...list];
  }

  /// Downloads [plugin]'s `codeUrl`, sha256-verifies against the
  /// manifest's `checksum`, then persists via the existing
  /// [PluginInstaller]. Throws if the HTTP fetch fails or the
  /// checksum doesn't match.
  Future<void> installFromAvailable(AvailablePlugin plugin) async {
    final codeUrl = _resolveUrl(plugin.repoUrl, plugin.entry.codeUrl);
    // Only fetch plugin code over http(s) — a manifest's `codeUrl` is
    // attacker-influenced, so refuse file://, data:, etc.
    if (!_isHttpUrl(codeUrl)) {
      throw PluginRepoInvalidException(
        codeUrl,
        const FormatException('codeUrl must be an http(s) URL'),
      );
    }
    final iconUrl = plugin.entry.iconUrl == null
        ? null
        : _resolveUrl(plugin.repoUrl, plugin.entry.iconUrl!);
    // GUARDED. `codeUrl` comes from the manifest, not from the user —
    // whoever controls a repo controls this string, so it gets the same
    // treatment as any URL untrusted plugin JS hands us: no non-http
    // schemes, no loopback / private / link-local hosts, redirects
    // re-validated per hop, and a response-size cap (the body is
    // buffered as a String, so an endless endpoint is an OOM otherwise).
    final response = await guardedFetch<String>(
      _dio,
      codeUrl,
      options: Options(responseType: ResponseType.plain),
    );
    final jsCode = response.data ?? '';
    final checksum = _stripChecksumPrefix(plugin.entry.checksum);
    await _installer.install(
      id: plugin.entry.id,
      name: plugin.entry.name,
      language: plugin.entry.language,
      version: plugin.entry.version,
      repoUrl: plugin.repoUrl,
      jsCode: jsCode,
      expectedSha256: checksum,
      iconPath: iconUrl,
      isNsfw: plugin.entry.nsfw,
    );
  }

  // ─── Internal helpers ──────────────────────────────────────────────

  Future<RepoManifest> _fetchManifest(String url) async {
    Map<String, dynamic> json;
    try {
      // NOT `guardedFetch`: this URL is the one the USER typed, and
      // self-hosting a repo on a LAN address is a legitimate thing to
      // do — the guard's private-host rule exists to stop third-party
      // JS reaching the LAN, which is a different situation. The size
      // cap still applies, because an endless response is an OOM
      // regardless of who chose the address.
      final response = await _dio.get<String>(
        url,
        options: Options(
          receiveTimeout: const Duration(seconds: 30),
          maxRedirects: kMaxGuardedRedirects,
        ),
      );
      final body = response.data ?? '{}';
      if (body.length > kMaxPluginResponseBytes) {
        throw PluginRepoInvalidException(
          url,
          StateError(
            'Manifest is larger than the ${kMaxPluginResponseBytes ~/ (1024 * 1024)} MB limit',
          ),
        );
      }
      json = jsonDecode(body) as Map<String, dynamic>;
    } catch (e) {
      throw PluginRepoInvalidException(url, e);
    }
    if (json['plugins'] is! List) {
      throw PluginRepoInvalidException(
        url,
        const FormatException('Missing "plugins" array'),
      );
    }
    try {
      return RepoManifest.fromJson(json, fallbackName: url);
    } catch (e) {
      throw PluginRepoInvalidException(url, e);
    }
  }

  /// If [relative] is already absolute (http(s)), returns it. Otherwise
  /// resolves against [base] via Dart's `Uri.resolve` which handles
  /// path-relative / origin-relative correctly.
  static String _resolveUrl(String base, String relative) {
    if (relative.startsWith('http://') || relative.startsWith('https://')) {
      return relative;
    }
    return Uri.parse(base).resolve(relative).toString();
  }

  /// True for `http`/`https` URLs only — used to refuse `file:`, `data:`,
  /// etc. for repo + plugin-code fetches.
  static bool _isHttpUrl(String url) {
    final scheme = Uri.tryParse(url.trim())?.scheme.toLowerCase();
    return scheme == 'http' || scheme == 'https';
  }

  /// Strips a leading `"sha256:"` prefix so the value matches
  /// `PluginInstaller`'s expected hex-digest format.
  static String _stripChecksumPrefix(String raw) {
    if (raw.toLowerCase().startsWith('sha256:')) {
      return raw.substring('sha256:'.length);
    }
    return raw;
  }

  /// Computes the sha256 hex digest of [code] in the same form as
  /// `PluginInstaller.computeChecksum`. Useful for tests that need to
  /// generate a matching checksum for a synthetic plugin.
  static String computeSha256(String code) {
    return sha256.convert(utf8.encode(code)).toString();
  }
}
