// Maps low-level errors to user-facing messages.
//
// Plugin failures bubble up to the UI as a `PluginException` whose
// message is whatever the host call threw — for network problems that's a
// `DioException` / `SocketException` string (e.g. "connectionError",
// "Failed host lookup", "socket is not connected"). Those are useless to
// a user, so the screens swap in a clear, localized "no connection"
// message when the error looks network-related.

import 'package:flutter/widgets.dart';

import '../../l10n/generated/app_localizations.dart';

/// Returns a localized "no internet connection" message when [error] looks
/// like a network/connection failure, or `null` otherwise (so the caller
/// falls back to its own feature-specific message). Matches on the error's
/// string form since it has usually been wrapped in a `PluginException` by
/// the time it reaches the UI.
String? connectionErrorMessage(BuildContext context, Object? error) {
  if (error == null) return null;
  final s = error.toString().toLowerCase();
  const needles = [
    'socketexception',
    'connectionerror',
    'connection error',
    'connection timed out',
    'connection timeout',
    'connection refused',
    'connection closed',
    'connection reset',
    'connection abort',
    'failed host lookup',
    'network is unreachable',
    'no address',
    'socket is not connected',
    'timeoutexception',
    'xmlhttprequest', // web
  ];
  for (final n in needles) {
    if (s.contains(n)) return AppLocalizations.of(context).errorNoConnection;
  }
  return null;
}

/// True when [error] looks like a network/connection failure.
bool isConnectionError(Object? error) {
  if (error == null) return false;
  final s = error.toString().toLowerCase();
  return s.contains('socketexception') ||
      s.contains('connectionerror') ||
      s.contains('connection error') ||
      s.contains('connection timed out') ||
      s.contains('connection refused') ||
      s.contains('failed host lookup') ||
      s.contains('network is unreachable') ||
      s.contains('no address') ||
      s.contains('socket is not connected') ||
      s.contains('timeoutexception');
}
