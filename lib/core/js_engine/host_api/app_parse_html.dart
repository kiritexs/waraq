// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// `app.parseHtml(html) → Promise<Node>` host API.
//
// JS gets a `_ParsedNode` proxy that wraps an integer handle. Each
// method (`text`, `html`, `attr`, `querySelector`, `querySelectorAll`)
// goes through the `AppParseHtml` channel to Dart, which resolves
// against a per-runtime registry of parsed `html.Document` / `html.Element`
// objects.
//
// Trade-off: every method call crosses the bridge (verbose plugin
// code), but typical novel scrapes run < 100 queries per page, so
// total round-trip cost stays well under 100 ms.
//
// Memory: handles are scoped to the runtime. When the runtime is
// disposed (per plugin invocation) the registry goes out of scope and
// gets garbage-collected. No explicit `.dispose()` needed in JS.

import 'dart:convert';

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../js_runtime.dart';

/// JS bootstrap. Defines `app.parseHtml(html)` returning a Promise that
/// resolves to a `_ParsedNode` instance with DOM-like methods.
const String _bootstrap = r'''
(function () {
  var __parseId = 0;
  var __parseCallbacks = {};

  if (typeof globalThis.app === 'undefined') globalThis.app = {};

  function _send(op, args) {
    return new Promise(function (resolve, reject) {
      __parseId += 1;
      var id = '' + __parseId;
      __parseCallbacks[id] = { resolve: resolve, reject: reject };
      sendMessage('AppParseHtml', JSON.stringify({
        id: id,
        op: op,
        args: args || {}
      }));
    });
  }

  class _ParsedNode {
    constructor(handle) { this._handle = handle; }
    text(opts) {
      return _send('text', {
        handle: this._handle,
        exclude: (opts && opts.exclude) || null
      });
    }
    html() {
      return _send('html', { handle: this._handle });
    }
    attr(name) {
      return _send('attr', { handle: this._handle, name: name });
    }
    querySelector(selector) {
      return _send('querySelector', {
        handle: this._handle,
        selector: selector
      }).then(function (h) {
        return h === null ? null : new _ParsedNode(h);
      });
    }
    querySelectorAll(selector) {
      return _send('querySelectorAll', {
        handle: this._handle,
        selector: selector
      }).then(function (arr) {
        return arr.map(function (h) { return new _ParsedNode(h); });
      });
    }
    remove() {
      return _send('remove', { handle: this._handle });
    }
  }

  globalThis.app.parseHtml = function (html) {
    return _send('parse', { html: html }).then(function (h) {
      return new _ParsedNode(h);
    });
  };

  globalThis.__parseHtmlResolve = function (id, result) {
    var cb = __parseCallbacks[id];
    if (cb) {
      delete __parseCallbacks[id];
      cb.resolve(result);
    }
  };

  globalThis.__parseHtmlReject = function (id, error) {
    var cb = __parseCallbacks[id];
    if (cb) {
      delete __parseCallbacks[id];
      cb.reject(new Error(error));
    }
  };
})();
''';

/// Per-runtime registry of parsed nodes. Each `setupAppParseHtml` call
/// gets its own. Cleaned up when the runtime is disposed.
class _NodeRegistry {
  int _nextHandle = 1;
  final Map<int, Object> _nodes = {};

  int register(Object node) {
    final id = _nextHandle++;
    _nodes[id] = node;
    return id;
  }

  Object? lookup(int handle) => _nodes[handle];
}

/// Installs `app.parseHtml(html) → Promise<Node>` on [runtime].
///
/// The Doc-like API mirrors the plugin contract:
///
/// ```javascript
/// const doc = await app.parseHtml(html);
/// const cards = await doc.querySelectorAll('.novel-card');
/// for (const card of cards) {
///   const titleEl = await card.querySelector('.title');
///   const title = titleEl ? await titleEl.text() : '';
///   const linkEl = await card.querySelector('a');
///   const url = linkEl ? await linkEl.attr('href') : '';
/// }
/// ```
Future<void> setupAppParseHtml(JsRuntime runtime) async {
  final registry = _NodeRegistry();

  runtime.registerChannel('AppParseHtml', (args) async {
    final map = args is Map ? args : const <String, dynamic>{};
    final id = (map['id'] as String?) ?? '';
    final op = (map['op'] as String?) ?? '';
    final opArgs =
        (map['args'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    try {
      final result = _executeOp(registry, op, opArgs);
      final encodedId = jsonEncode(id);
      final encodedResult = jsonEncode(result);
      runtime.evaluate('__parseHtmlResolve($encodedId, $encodedResult);');
    } catch (e) {
      final encodedId = jsonEncode(id);
      final encodedError = jsonEncode(e.toString());
      runtime.evaluate('__parseHtmlReject($encodedId, $encodedError);');
    }
  });

  await runtime.evaluateOrThrow(_bootstrap);
}

/// Dispatches a single op against the registry. Pure function — easy
/// to unit-test once we have integration tests in Phase 2.8.
dynamic _executeOp(
  _NodeRegistry registry,
  String op,
  Map<String, dynamic> args,
) {
  switch (op) {
    case 'parse':
      final html = (args['html'] as String?) ?? '';
      final doc = html_parser.parse(html);
      return registry.register(doc);

    case 'text':
      final node = _resolveNode(registry, args['handle']);
      // Optional `exclude` selector — strip matching descendants before
      // reading text (one host call instead of N per-node removes). We
      // operate on a CLONE so the read is non-destructive: a later
      // `.html()` / `.text()` on the same handle still sees the original
      // DOM (cheerio's `.text()` doesn't mutate either).
      final exclude = args['exclude'] as String?;
      if (node is dom.Element && exclude != null && exclude.isNotEmpty) {
        final scratch = node.clone(true);
        for (final el in scratch.querySelectorAll(exclude)) {
          el.remove();
        }
        return scratch.text;
      }
      if (node is dom.Document) return node.body?.text ?? '';
      if (node is dom.Element) return node.text;
      return '';

    case 'html':
      final node = _resolveNode(registry, args['handle']);
      if (node is dom.Document) return node.body?.innerHtml ?? '';
      if (node is dom.Element) return node.innerHtml;
      return '';

    case 'attr':
      final name = (args['name'] as String?) ?? '';
      final node = _resolveNode(registry, args['handle']);
      if (node is dom.Element) return node.attributes[name];
      return null;

    case 'querySelector':
      final selector = (args['selector'] as String?) ?? '';
      final node = _resolveNode(registry, args['handle']);
      dom.Element? found;
      if (node is dom.Document) {
        found = node.querySelector(selector);
      } else if (node is dom.Element) {
        found = node.querySelector(selector);
      }
      return found == null ? null : registry.register(found);

    case 'querySelectorAll':
      final selector = (args['selector'] as String?) ?? '';
      final node = _resolveNode(registry, args['handle']);
      List<dom.Element> found = const [];
      if (node is dom.Document) {
        found = node.querySelectorAll(selector);
      } else if (node is dom.Element) {
        found = node.querySelectorAll(selector);
      }
      return found.map(registry.register).toList();

    case 'remove':
      // Detach the element from its parent (cheerio `.remove()`
      // parity). No-op on a Document / already-detached node.
      final node = _resolveNode(registry, args['handle']);
      if (node is dom.Element) node.remove();
      return null;

    default:
      throw ArgumentError('Unknown app.parseHtml op: $op');
  }
}

Object? _resolveNode(_NodeRegistry registry, dynamic rawHandle) {
  final handle = rawHandle is int ? rawHandle : int.tryParse('$rawHandle');
  if (handle == null) return null;
  return registry.lookup(handle);
}
