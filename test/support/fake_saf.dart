// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// An in-memory Storage Access Framework tree, for testing code written
// against `saf_util` / `saf_stream` without a device.
//
// It reproduces the SAF behaviours the app has been bitten by, because a
// fake that is kinder than the real thing proves nothing:
//
//   * SAF never replaces a same-named document. Writing without
//     `overwrite: true` — or renaming onto a name that is taken — invents
//     `name (1).ext` and keeps the original.
//   * A document's URI is opaque and CHANGES on rename.
//   * A revoked grant makes the tree unreachable: `exists` says false and
//     everything else throws.
//
// [failNextRename] stands in for the process being killed between writing
// a file and renaming it into place, which Android does freely to a
// backgrounded app.

import 'dart:typed_data';

import 'package:saf_stream/saf_stream.dart';
import 'package:saf_stream/saf_stream_platform_interface.dart';
import 'package:saf_util/saf_util.dart';
import 'package:saf_util/saf_util_platform_interface.dart';

class _Node {
  _Node(this.name, {required this.isDir, this.parent});

  String name;
  final bool isDir;
  String? parent;
  Uint8List bytes = Uint8List(0);

  /// Child name → child uri.
  final Map<String, String> children = {};
}

class FakeSaf {
  FakeSaf() {
    _nodes[rootUri] = _Node('Waraq', isDir: true);
  }

  static const String rootUri = 'content://fake/tree/root';

  final Map<String, _Node> _nodes = {};
  int _nextId = 0;

  /// The user revoked the folder grant, or the folder was deleted.
  bool revoked = false;

  /// The next `rename` fails, as if the process died just before it.
  bool failNextRename = false;

  late final SafUtil util = _FakeSafUtil(this);
  late final SafStream stream = _FakeSafStream(this);

  /// Names in the folder at [path] (folder names from the root), sorted.
  List<String> namesIn(List<String> path) {
    var uri = rootUri;
    for (final name in path) {
      final next = _nodes[uri]?.children[name];
      if (next == null) return const [];
      uri = next;
    }
    return _nodes[uri]!.children.keys.toList()..sort();
  }

  // ─── Internals shared by the two fakes ──────────────────────────────

  void _checkReachable() {
    if (revoked) throw Exception('SecurityException: permission revoked');
  }

  _Node _dir(String uri) {
    _checkReachable();
    final node = _nodes[uri];
    if (node == null || !node.isDir) throw Exception('No such folder: $uri');
    return node;
  }

  SafDocumentFile _doc(String uri) {
    final n = _nodes[uri]!;
    return SafDocumentFile(
      uri: uri,
      name: n.name,
      isDir: n.isDir,
      length: n.bytes.length,
      lastModified: 0,
    );
  }

  /// SAF's own collision rule: never replace, invent ` (1)`.
  String _freeName(_Node dir, String name) {
    if (!dir.children.containsKey(name)) return name;
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    for (var i = 1; ; i++) {
      final candidate = '$base ($i)$ext';
      if (!dir.children.containsKey(candidate)) return candidate;
    }
  }

  String _add(String parentUri, String name, {required bool isDir}) {
    final uri = 'content://fake/doc/${_nextId++}';
    _nodes[uri] = _Node(name, isDir: isDir, parent: parentUri);
    _nodes[parentUri]!.children[name] = uri;
    return uri;
  }

  void _remove(String uri) {
    final node = _nodes.remove(uri);
    if (node == null) return;
    for (final child in node.children.values.toList()) {
      _remove(child);
    }
    final parent = node.parent;
    if (parent != null) _nodes[parent]?.children.remove(node.name);
  }
}

class _FakeSafUtil implements SafUtil {
  _FakeSafUtil(this._saf);

  final FakeSaf _saf;

  @override
  Future<bool> exists(String uri, bool isDir) async {
    if (_saf.revoked) return false;
    final node = _saf._nodes[uri];
    return node != null && node.isDir == isDir;
  }

  @override
  Future<List<SafDocumentFile>> list(String uri) async => [
    for (final child in _saf._dir(uri).children.values) _saf._doc(child),
  ];

  @override
  Future<SafDocumentFile?> child(String uri, List<String> names) async {
    var current = uri;
    _saf._dir(current);
    for (final name in names) {
      final next = _saf._nodes[current]?.children[name];
      if (next == null) return null;
      current = next;
    }
    return _saf._doc(current);
  }

  @override
  Future<SafDocumentFile> mkdirp(String uri, List<String> names) async {
    var current = uri;
    _saf._dir(current);
    for (final name in names) {
      current =
          _saf._nodes[current]!.children[name] ??
          _saf._add(current, name, isDir: true);
    }
    return _saf._doc(current);
  }

  @override
  Future<void> delete(String uri, bool isDir) async {
    _saf._checkReachable();
    if (!_saf._nodes.containsKey(uri)) throw Exception('No such document');
    _saf._remove(uri);
  }

  @override
  Future<SafDocumentFile> rename(String uri, bool isDir, String newName) async {
    _saf._checkReachable();
    if (_saf.failNextRename) {
      _saf.failNextRename = false;
      throw Exception('process killed');
    }
    final node = _saf._nodes.remove(uri);
    if (node == null) throw Exception('No such document');
    final parent = _saf._nodes[node.parent]!;
    parent.children.remove(node.name);
    // Renaming onto a taken name does not replace it either.
    node.name = _saf._freeName(parent, newName);
    final renamed = 'content://fake/doc/${_saf._nextId++}';
    _saf._nodes[renamed] = node;
    parent.children[node.name] = renamed;
    return _saf._doc(renamed);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSafStream implements SafStream {
  _FakeSafStream(this._saf);

  final FakeSaf _saf;

  @override
  Future<SafNewFile> writeFileBytes(
    String treeUri,
    String fileName,
    String mime,
    Uint8List data, {
    bool? overwrite,
    bool? append,
  }) async {
    final dir = _saf._dir(treeUri);
    final existing = dir.children[fileName];
    final String uri;
    final String name;
    if (overwrite == true && existing != null) {
      uri = existing;
      name = fileName;
    } else {
      name = _saf._freeName(dir, fileName);
      uri = _saf._add(treeUri, name, isDir: false);
    }
    _saf._nodes[uri]!.bytes = Uint8List.fromList(data);
    return SafNewFile(Uri.parse(uri), name);
  }

  @override
  Future<Uint8List> readFileBytes(String uri, {int? start, int? count}) async {
    _saf._checkReachable();
    final node = _saf._nodes[uri];
    if (node == null || node.isDir) throw Exception('No such file: $uri');
    return node.bytes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
