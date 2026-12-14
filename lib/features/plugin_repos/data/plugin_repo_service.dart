// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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
import '../../../core/utils/logger.dart';
import 'repo_names.dart';

/// One plugin entry as advertised by an `index.min.json` manifest.
class RepoManifestEntry {
  const RepoManifestEntry({
    required this.id,
    required this.name,
    required this.version,
    required this.language,
    required this.codeUrl,
    this.checksum,
    this.iconUrl,
    this.nsfw = false,
    this.minAppVersion = '0.0.0',
    this.description,
  });

  factory RepoManifestEntry.fromJson(Map<String, dynamic> json) {
    // Explicit, per-field validation rather than `as String`. A cast
    // failure here used to be a TypeError that escaped through
    // `RepoManifest.fromJson`'s `.map()` and rejected the WHOLE repo —
    // hundreds of working plugins refused because one entry was
    // missing a field. Same defect class as the restore path, where one
    // malformed row aborted everything.
    String require(String key) {
      final v = json[key];
      if (v is! String || v.trim().isEmpty) {
        throw FormatException('Entry is missing a usable "$key"');
      }
      return v;
    }

    return RepoManifestEntry(
      id: require('id'),
      name: require('name'),
      version: require('version'),
      language: require('language'),
      iconUrl: json['iconUrl'] as String?,
      codeUrl: require('codeUrl'),
      // OPTIONAL. Neither Mihon nor LNReader publishes a per-file
      // digest, and requiring one meant a perfectly good repo could
      // not be added at all. Absent means "this repo does not
      // advertise one", which is a different thing from "it does not
      // match" — see [_usableChecksum].
      checksum: json['checksum'] as String?,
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

  /// Expected sha256 of `plugin.js` as a `"sha256:hex"` string, or
  /// null when the repo does not advertise one.
  final String? checksum;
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
    this.localizedNames = const {},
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
      // Optional per-language names — see repo_names.dart.
      localizedNames: parseRepoNames(repo['names']),
      maintainer: repo['maintainer'] as String?,
      // Skip what we cannot read instead of rejecting everything. A
      // repo is a list of independent plugins; one bad row says
      // nothing about the other two hundred.
      plugins: [for (final raw in plugins) ?_tryParseEntry(raw)],
    );
  }

  static RepoManifestEntry? _tryParseEntry(Map<String, dynamic> raw) {
    try {
      return RepoManifestEntry.fromJson(raw);
    } catch (e) {
      log.w('[repo] skipping unreadable manifest entry: $e');
      return null;
    }
  }

  final String name;

  /// The repository's name per app language (language code → name); empty
  /// when it gave only [name].
  final Map<String, String> localizedNames;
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
    this.repoNames = const {},
  });

  final RepoManifestEntry entry;
  final int repoId;

  /// The URL the user originally pasted — used as the base for
  /// resolving the entry's relative `codeUrl` / `iconUrl`.
  final String repoUrl;
  final String repoName;

  /// The repository's name per app language; see [repoNameIn].
  final Map<String, String> repoNames;

  /// The repository's name for [languageCode], else its default name.
  String repoNameIn(String languageCode) => repoDisplayName(
    name: repoName,
    names: repoNames,
    languageCode: languageCode,
  );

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
/// The cause when another repository already uses the URL being set.
class PluginRepoDuplicateUrl implements Exception {
  const PluginRepoDuplicateUrl();
  @override
  String toString() => 'Another repository already uses this URL';
}

class PluginRepoInvalidException implements Exception {
  PluginRepoInvalidException(this.url, this.cause);
  final String url;
  final Object cause;
  @override
  String toString() => 'PluginRepoInvalidException($url): $cause';
}

/// Hard wall-clock budget for one repository network call.
///
/// The shared Dio already sets `connectTimeout` and `receiveTimeout`,
/// and neither is a deadline. Dio's own documentation describes
/// `receiveTimeout` as "the duration during data transfer of each byte
/// event, rather than the total duration of the receiving" — so a server
/// that dribbles one byte every 29 seconds keeps a request alive
/// forever. `listAvailable` waits on EVERY enabled repo and swallows
/// per-repo errors, so one such server held the whole Extensions list,
/// and its spinner, indefinitely — indistinguishable from a slow one.
///
/// 30 s is generous for a JSON manifest and short enough that a user
/// watching a spinner gets an answer rather than a guess.
const Duration kRepoFetchDeadline = Duration(seconds: 30);

/// CRUD + sync + install operations against the plugin-repository
/// system. Stateless — wraps the [AppDatabase], [Dio], and the
/// existing [PluginInstaller].
class PluginRepoService {
  PluginRepoService({
    required AppDatabase db,
    required Dio dio,
    required PluginInstaller installer,
    Duration fetchDeadline = kRepoFetchDeadline,
  }) : _db = db,
       _dio = dio,
       _installer = installer,
       _deadline = fetchDeadline;

  final AppDatabase _db;
  final Dio _dio;
  final PluginInstaller _installer;
  final Duration _deadline;

  /// Runs [send] under a hard wall-clock deadline, cancelling the
  /// request when it expires.
  ///
  /// The cancel matters as much as the timeout. A deadline that only
  /// stops WAITING leaves the socket open, still reading a body nobody
  /// will use — on mobile data, for a repo that is never going to
  /// answer. Handing the [CancelToken] down means the request is torn
  /// down, not orphaned.
  ///
  /// Written with a [Completer] rather than `Future.timeout` on purpose:
  /// once the deadline has fired, the underlying future still completes
  /// later with the cancellation error, and with `.timeout` that lands
  /// as an unhandled async error. Here it arrives at an already-completed
  /// completer and is dropped, which is the correct handling — it is an
  /// error we caused deliberately and have already reported.
  Future<T> _withDeadline<T>(Future<T> Function(CancelToken) send) {
    final token = CancelToken();
    final completer = Completer<T>();
    final timer = Timer(_deadline, () {
      if (completer.isCompleted) return;
      // Cancel BEFORE reporting, so the socket is already being torn
      // down by the time the caller reacts to the timeout.
      token.cancel('Waraq: repository fetch deadline');
      completer.completeError(
        TimeoutException('Repository did not respond', _deadline),
      );
    });
    // `Future.sync`, not a bare call: a `send` that threw SYNCHRONOUSLY
    // would escape before `whenComplete(timer.cancel)` below is attached,
    // leaving the timer armed to complete a completer nobody listens to
    // — an unhandled TimeoutException 30 s later. Every current caller is
    // async, so this guards the invariant rather than a live bug.
    Future.sync(() => send(token)).then(
      (value) {
        if (!completer.isCompleted) completer.complete(value);
      },
      onError: (Object e, StackTrace s) {
        if (!completer.isCompleted) completer.completeError(e, s);
      },
    );
    return completer.future.whenComplete(timer.cancel);
  }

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
            localizedNames: Value(encodeRepoNames(manifest.localizedNames)),
            url: url,
            lastSyncedAt: Value(DateTime.now()),
          ),
        );
  }

  /// Re-fetches the manifest for the given repo id and bumps
  /// `lastSyncedAt`. Throws if the fetch fails — UI surfaces a
  /// toast in that case so the cached manifest stays in place.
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
        localizedNames: Value(encodeRepoNames(manifest.localizedNames)),
        lastSyncedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Points an existing repo at a different URL.
  ///
  /// Validated the same way as [addRepo] — the manifest has to fetch and
  /// parse before the row moves, so a typo leaves the working URL in
  /// place instead of replacing it with a dead one.
  ///
  /// `plugin_repos.url` is UNIQUE, so editing one repo onto another's
  /// URL would fail deep inside SQLite with a constraint error the UI
  /// could only show as "something went wrong". It is caught here and
  /// reported as what it is.
  Future<void> updateRepoUrl(int repoId, String url) async {
    final trimmed = url.trim();
    if (!_isHttpUrl(trimmed)) {
      throw PluginRepoInvalidException(
        trimmed,
        const FormatException('Repo URL must be http(s)'),
      );
    }
    final clash =
        await (_db.select(_db.pluginRepos)
              ..where((t) => t.url.equals(trimmed) & t.id.isNotValue(repoId))
              ..limit(1))
            .getSingleOrNull();
    if (clash != null) {
      throw PluginRepoInvalidException(trimmed, const PluginRepoDuplicateUrl());
    }
    // Fetch BEFORE writing: a URL that does not serve a manifest must
    // not replace one that does.
    final manifest = await _fetchManifest(trimmed);
    await (_db.update(
      _db.pluginRepos,
    )..where((t) => t.id.equals(repoId))).write(
      PluginReposCompanion(
        url: Value(trimmed),
        name: Value(manifest.name),
        localizedNames: Value(encodeRepoNames(manifest.localizedNames)),
        lastSyncedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Turns a repository off (its extensions leave Available, and it is
  /// not fetched) or back on. Installed extensions are untouched.
  Future<void> setRepoEnabled(int repoId, {required bool enabled}) async {
    await (_db.update(_db.pluginRepos)..where((t) => t.id.equals(repoId)))
        .write(PluginReposCompanion(enabled: Value(enabled)));
  }

  /// Deletes a repo row. Installed plugins are NOT removed — they stay
  /// in `plugins` and just stop receiving updates from this URL.
  Future<void> removeRepo(int repoId) async {
    await (_db.delete(_db.pluginRepos)..where((t) => t.id.equals(repoId))).go();
  }

  /// Puts back a repository [removeRepo] took away — the same row, id
  /// included, so it returns exactly where it was. (Nothing cascades from
  /// a repository: its installed sources never left.)
  Future<void> restoreRepo(PluginRepoEntity repo) =>
      _db.into(_db.pluginRepos).insertOnConflictUpdate(repo);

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
                repoNames: manifest.localizedNames,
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
    // Same deadline as the manifest fetch, for the same reason: without
    // one the Install button spins forever against a repo that has
    // stopped answering.
    final response = await _withDeadline(
      (token) => guardedFetch<String>(
        _dio,
        codeUrl,
        cancelToken: token,
        options: Options(responseType: ResponseType.plain),
        // The repo's OWN host is exempt from the private-address rule,
        // because the user typed that URL — the same reason
        // `_fetchManifest` below is unguarded. Without this the two
        // disagreed: the manifest on a self-hosted address loaded, and
        // the plugin.js beside it did not.
        trustedHosts: trustedHostsFor(plugin.repoUrl),
      ),
    );
    final jsCode = response.data ?? '';
    final checksum = _usableChecksum(plugin.entry.checksum);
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
      final response = await _withDeadline(
        (token) => _dio.get<String>(
          url,
          cancelToken: token,
          options: Options(
            receiveTimeout: const Duration(seconds: 30),
            maxRedirects: kMaxGuardedRedirects,
          ),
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

  /// The manifest's checksum reduced to a digest we can actually
  /// verify against, or null when there is nothing verifiable.
  ///
  /// Null means "this repo does not advertise a digest" and the install
  /// proceeds unverified — the same position Mihon and LNReader take,
  /// and the plugin runs sandboxed in a worker isolate either way. That
  /// is a deliberately different outcome from a digest that is present
  /// and WRONG, which still aborts.
  ///
  /// Two values used to reach the verifier and fail forever:
  ///
  /// * **The empty string.** `""` is not null, so verification ran and
  ///   could never pass. Every install from such a repo died with
  ///   "expected sha256:, got sha256:<64 hex>" and no way around it.
  /// * **Anything that is not a sha256 digest** — an md5, a git blob
  ///   hash, a placeholder. It cannot match a sha256 by construction,
  ///   so enforcing it only bricks the install; we cannot verify what
  ///   we cannot parse, and we say so in the log rather than pretending
  ///   the check happened.
  static String? _usableChecksum(String? raw) {
    if (raw == null) return null;
    var value = raw.trim();
    if (value.toLowerCase().startsWith('sha256:')) {
      value = value.substring('sha256:'.length).trim();
    }
    if (value.isEmpty) return null;
    if (!_sha256Hex.hasMatch(value)) {
      log.w(
        '[repo] ignoring an unreadable checksum (not a sha256 digest): '
        '"$raw"',
      );
      return null;
    }
    return value;
  }

  static final RegExp _sha256Hex = RegExp(r'^[0-9a-fA-F]{64}$');

  /// Computes the sha256 hex digest of [code] in the same form as
  /// `PluginInstaller.computeChecksum`. Useful for tests that need to
  /// generate a matching checksum for a synthetic plugin.
  static String computeSha256(String code) {
    return sha256.convert(utf8.encode(code)).toString();
  }
}
