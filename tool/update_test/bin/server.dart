// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A local stand-in for GitHub, for testing Waraq's updater on a real
// install without publishing anything (docs/RELEASING.md, "Testing an
// update"). Listens on 127.0.0.1 only:
//
//   /api.github.com/repos/<owner>/<repo>/releases  -> <root>/releases.json
//   /github.com/<owner>/<repo>/releases/download/<tag>/<name>
//                                                   -> <root>/files/<tag>/<name>
//
// Files are served with HTTP Range (206), so downloads can resume.
// <root>/throttle.txt, when present, holds bytes per second for downloads
// (read on every request). Every request is appended to <root>/server.log.
//
//   dart run bin/server.dart <root> [port] [address]   (8765, 127.0.0.1)
import 'dart:async';
import 'dart:io';

Future<void> main(List<String> args) async {
  final root = Directory(args.isEmpty ? 'root' : args[0]);
  final port = args.length > 1 ? int.parse(args[1]) : 8765;
  await root.create(recursive: true);
  final log = File('${root.path}/server.log');
  // A phone tests over Wi-Fi: the computer's address as the third
  // argument (docs/RELEASING.md, "Testing an update").
  final host = args.length > 2
      ? InternetAddress(args[2])
      : InternetAddress.loopbackIPv4;
  final server = await HttpServer.bind(host, port);
  stdout.writeln('serving ${root.absolute.path} on 127.0.0.1:$port');
  await for (final req in server) {
    unawaited(_handle(req, root, log));
  }
}

final _list = RegExp(r'^/api\.github\.com/repos/[^/]+/[^/]+/releases$');
final _file = RegExp(
  r'^/github\.com/[^/]+/[^/]+/releases/download/([^/]+)/([^/]+)$',
);

Future<void> _handle(HttpRequest req, Directory root, File log) async {
  final path = Uri.decodeComponent(req.uri.path);
  final range = req.headers.value(HttpHeaders.rangeHeader);
  final res = req.response;
  var status = 404;
  var sent = 0;
  try {
    if (_list.hasMatch(path)) {
      final list = File('${root.path}/releases.json');
      final body = await list.exists()
          ? await list.readAsBytes()
          : '[]'.codeUnits;
      status = 200;
      res
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..add(body);
      sent = body.length;
    } else if (_file.firstMatch(path) case final m?) {
      final f = File('${root.path}/files/${m[1]}/${m[2]}');
      if (await f.exists()) {
        final length = await f.length();
        var start = 0;
        var end = length - 1;
        final r = RegExp(r'^bytes=(\d+)-(\d*)$').firstMatch(range ?? '');
        if (r != null) {
          start = int.parse(r[1]!);
          if (r[2]!.isNotEmpty) end = int.parse(r[2]!);
        }
        if (start >= length) {
          status = 416;
          res
            ..statusCode = 416
            ..headers.set('content-range', 'bytes */$length');
        } else {
          status = r == null ? 200 : 206;
          res.statusCode = status;
          if (r != null) {
            res.headers.set('content-range', 'bytes $start-$end/$length');
          }
          res.headers.set('accept-ranges', 'bytes');
          res.contentLength = end - start + 1;
          final throttle = File('${root.path}/throttle.txt');
          final perSecond = await throttle.exists()
              ? int.tryParse((await throttle.readAsString()).trim())
              : null;
          await for (final chunk in f.openRead(start, end + 1)) {
            if (perSecond == null) {
              res.add(chunk);
              sent += chunk.length;
              continue;
            }
            // About perSecond bytes a second, in tenths.
            final slice = (perSecond / 10).ceil();
            for (var i = 0; i < chunk.length; i += slice) {
              final part = chunk.sublist(i, (i + slice).clamp(0, chunk.length));
              res.add(part);
              sent += part.length;
              await res.flush();
              await Future<void>.delayed(const Duration(milliseconds: 100));
            }
          }
        }
      }
    }
    if (status == 404) res.statusCode = 404;
    await res.close();
  } catch (e) {
    status = -1;
    stderr.writeln('$path: $e');
    try {
      await res.close();
    } catch (_) {}
  } finally {
    await log.writeAsString(
      '${DateTime.now().toIso8601String()} ${req.method} $path'
      '${range == null ? '' : ' range=$range'} -> $status sent=$sent\n',
      mode: FileMode.append,
      flush: true,
    );
  }
}
