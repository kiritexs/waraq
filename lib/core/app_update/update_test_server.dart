// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:http/http.dart' as http;

/// Makes an HTTP client, for the updater's release list and downloads.
typedef HttpClientFactory = http.Client Function();

/// A local server standing in for GitHub, for testing updates on a real
/// install without publishing anything (docs/RELEASING.md, "Testing an update";
/// the server is tool/update_test/bin/server.dart). A build made with
/// `--dart-define=WARAQ_UPDATE_TEST_SERVER=http://127.0.0.1:8765` sends
/// every request of the updater there, path and query unchanged, under a
/// first path segment naming the host (`/api.github.com/repos/...`,
/// `/github.com/...`). Release builds leave it empty: GitHub itself.
const updateTestServer = String.fromEnvironment('WARAQ_UPDATE_TEST_SERVER');

/// A client factory for [updateTestServer], or null when it isn't set.
HttpClientFactory? updateTestClientFactory() {
  if (updateTestServer.isEmpty) return null;
  return testServerClientFactory(Uri.parse(updateTestServer));
}

/// A client factory sending every request to [server] (see
/// [updateTestServer]); tests use it with a server of their own.
HttpClientFactory testServerClientFactory(Uri server) =>
    () => _ToTestServer(server, http.Client());

class _ToTestServer extends http.BaseClient {
  _ToTestServer(this._server, this._inner);

  final Uri _server;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final url = request.url;
    final moved = _server.replace(
      path: '/${url.host}${url.path}',
      query: url.hasQuery ? url.query : null,
    );
    final copy = http.StreamedRequest(request.method, moved)
      ..headers.addAll(request.headers)
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection;
    request.finalize().listen(
      copy.sink.add,
      onError: copy.sink.addError,
      onDone: copy.sink.close,
      cancelOnError: true,
    );
    return _inner.send(copy);
  }

  @override
  void close() => _inner.close();
}
