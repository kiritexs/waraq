// What went wrong on the last library update, kept until the next one.
//
// Mihon writes the failures to a text file and opens it in whatever text
// viewer the phone has. Waraq keeps them in the database and shows them on
// a screen of its own (`update_errors_screen.dart`): grouped by what went
// wrong and by source, each novel one tap from its page, and the whole lot
// one tap from a retry.
//
// The UI picks its message by [UpdateErrorKind], never by the exception's
// text. The one exception is [UpdateErrorKind.source]: a plugin's own
// error message is written for readers ("Sea Novel lists no novels right
// now"), so it is kept — cleaned of the `PluginException(id): Exception:`
// wrapping — and shown as the detail line under the novel.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugins/plugin_service.dart';
import '../../../core/plugins/plugin_trust_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/error_messages.dart';

/// Why one novel failed to update. Ordered as the errors screen lists the
/// groups: what the user can act on first.
enum UpdateErrorKind {
  /// No connection, DNS failure, connection reset.
  connection,

  /// Cloudflare wants a check the user can pass in the app's browser.
  cloudflareChallenge,

  /// Cloudflare refused outright (rate limit, ban).
  cloudflareBlocked,

  /// The source is not installed any more.
  sourceMissing,

  /// The user disabled the source.
  sourceDisabled,

  /// The source's stored code no longer matches what was installed.
  sourceUntrusted,

  /// The source did not answer in time.
  timeout,

  /// The source itself reported an error (its message is kept).
  source,

  /// Anything else.
  other;

  static UpdateErrorKind? fromKey(String? key) {
    for (final k in values) {
      if (k.name == key) return k;
    }
    return null;
  }
}

/// Classifies [error] — most specific first, because a Cloudflare failure
/// arrives wrapped in a PluginException and a timeout can look like a
/// connection error.
UpdateErrorKind classifyUpdateError(Object error) {
  if (error is UntrustedPluginException) return UpdateErrorKind.sourceUntrusted;
  if (isCloudflareBlocked(error)) return UpdateErrorKind.cloudflareBlocked;
  if (isCloudflareError(error)) return UpdateErrorKind.cloudflareChallenge;
  if (error is PluginException) {
    if (error.message == 'Plugin not installed') {
      return UpdateErrorKind.sourceMissing;
    }
    if (error.message == 'Plugin is disabled') {
      return UpdateErrorKind.sourceDisabled;
    }
    if (error.message.contains('to respond.') &&
        error.message.startsWith('This source took longer than')) {
      return UpdateErrorKind.timeout;
    }
  }
  if (isConnectionError(error)) return UpdateErrorKind.connection;
  if (isPluginError(error)) return UpdateErrorKind.source;
  return UpdateErrorKind.other;
}

/// A plugin error's own message, without the layers of wrapping it picks
/// up on its way from the worker isolate. Null when nothing readable is
/// left.
String? pluginErrorDetail(Object error) {
  var s = error is PluginException ? error.message : error.toString();
  s = s.replaceFirst(RegExp(r'^PluginException\([^)]*\):\s*'), '');
  // `Exception: Exception: …` — one per rethrow across the isolate hop.
  while (s.startsWith('Exception: ')) {
    s = s.substring('Exception: '.length);
  }
  s = s.trim();
  // A JavaScript engine error is a bug in the plugin, not a message for a
  // reader ("TypeError: cannot read property 'x' of undefined"): the
  // heading's "The source reported an error" is all that helps.
  if (_jsEngineError.hasMatch(s)) return null;
  return s.isEmpty ? null : s;
}

final RegExp _jsEngineError = RegExp(
  r'^(TypeError|ReferenceError|SyntaxError|RangeError|InternalError|EvalError|URIError)\b',
);

/// One novel that failed.
class UpdateFailure {
  const UpdateFailure({
    required this.novelId,
    required this.novelTitle,
    required this.sourceId,
    required this.kind,
    this.detail,
  });

  final int novelId;
  final String novelTitle;
  final String sourceId;
  final UpdateErrorKind kind;

  /// The plugin's own message, for [UpdateErrorKind.source] only.
  final String? detail;

  Map<String, Object?> toJson() => {
    'novelId': novelId,
    'title': novelTitle,
    'sourceId': sourceId,
    'kind': kind.name,
    if (detail != null) 'detail': detail,
  };

  static UpdateFailure? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['novelId'];
    final title = json['title'];
    final sourceId = json['sourceId'];
    final kind = UpdateErrorKind.fromKey(json['kind'] as String?);
    if (id is! int || title is! String || sourceId is! String || kind == null) {
      return null;
    }
    final detail = json['detail'];
    return UpdateFailure(
      novelId: id,
      novelTitle: title,
      sourceId: sourceId,
      kind: kind,
      detail: detail is String ? detail : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UpdateFailure &&
      other.novelId == novelId &&
      other.novelTitle == novelTitle &&
      other.sourceId == sourceId &&
      other.kind == kind &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(novelId, novelTitle, sourceId, kind, detail);
}

/// The failures of the last update that finished, and when it finished.
class UpdateErrorLog {
  const UpdateErrorLog({required this.at, required this.failures});

  static const UpdateErrorLog empty = UpdateErrorLog(at: null, failures: []);

  final DateTime? at;
  final List<UpdateFailure> failures;

  bool get isEmpty => failures.isEmpty;

  String encode() => jsonEncode({
    'at': at?.toIso8601String(),
    'failures': [for (final f in failures) f.toJson()],
  });

  /// Unreadable means empty: a corrupt log must not take the Updates
  /// screen down with it.
  static UpdateErrorLog decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return empty;
      final list = json['failures'];
      return UpdateErrorLog(
        at: DateTime.tryParse('${json['at']}'),
        failures: [
          if (list is List)
            for (final f in list.map(UpdateFailure.fromJson)) ?f,
        ],
      );
    } on FormatException {
      return empty;
    }
  }
}

/// Reads and writes the log through the settings table.
extension UpdateErrorLogStore on AppSettingsService {
  Future<UpdateErrorLog> getUpdateErrorLog() async =>
      UpdateErrorLog.decode(await get(AppSettingKeys.libraryUpdateErrors));

  Future<void> setUpdateErrorLog(UpdateErrorLog log) =>
      set(AppSettingKeys.libraryUpdateErrors, log.encode());

  Stream<UpdateErrorLog> watchUpdateErrorLog() =>
      watch(AppSettingKeys.libraryUpdateErrors).map(UpdateErrorLog.decode);

  /// Marks [failures] as seen: the banner stays down until a novel that
  /// is NOT among them fails. Replaces, never adds to, the seen set — a
  /// novel that recovers and later fails again is news again.
  Future<void> dismissUpdateFailures(Iterable<UpdateFailure> failures) => set(
    AppSettingKeys.libraryUpdateErrorsDismissed,
    jsonEncode(({for (final f in failures) f.novelId}.toList()..sort())),
  );

  Stream<Set<int>> watchDismissedUpdateFailures() =>
      watch(AppSettingKeys.libraryUpdateErrorsDismissed).map(_decodeIds);
}

/// Unreadable means nothing dismissed: the banner showing once more is the
/// safe way to be wrong.
Set<int> _decodeIds(String? raw) {
  if (raw == null || raw.isEmpty) return const {};
  try {
    final json = jsonDecode(raw);
    return {
      if (json is List)
        for (final id in json)
          if (id is int) id,
    };
  } on FormatException {
    return const {};
  }
}

/// The last update's failures, live — the Updates banner and the errors
/// screen both watch it.
final updateErrorLogProvider = StreamProvider<UpdateErrorLog>(
  (ref) => ref.watch(appSettingsServiceProvider).watchUpdateErrorLog(),
);

final dismissedUpdateFailuresProvider = StreamProvider<Set<int>>(
  (ref) => ref.watch(appSettingsServiceProvider).watchDismissedUpdateFailures(),
);

/// Whether the last update's failures hold anything the user has not
/// seen. Mihon re-notifies on every run; a banner that does that over
/// sources the user knowingly keeps (dead, Cloudflare-walled) is a
/// warning that stops being read — so only a NEW failing novel raises it.
bool hasUnseenUpdateFailures(UpdateErrorLog log, Set<int> dismissed) =>
    log.failures.any((f) => !dismissed.contains(f.novelId));

/// The last update's failures as the Updates screen shows them; null
/// until both halves have loaded, so the banner never flashes up and
/// straight back down.
final updateFailuresSummaryProvider =
    Provider<({List<UpdateFailure> failures, bool unseen})?>((ref) {
      final log = ref.watch(updateErrorLogProvider).valueOrNull;
      final dismissed = ref.watch(dismissedUpdateFailuresProvider).valueOrNull;
      if (log == null || dismissed == null) return null;
      return (
        failures: log.failures,
        unseen: hasUnseenUpdateFailures(log, dismissed),
      );
    });
