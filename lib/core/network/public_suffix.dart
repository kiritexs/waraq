// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which domains are public suffixes — `com`, `co.uk`, `com.sa`, `github.io`
// — under which anyone can register a site.
//
// A cookie scoped to a public suffix reaches every site under it, so the
// cookie jar refuses one (`domain_checked_cookie_jar.dart`). A single-label
// check catches `com` but not `co.uk`, `com.sa` or `com.eg`, which is where
// many of the sources this app reads live. Mozilla's Public Suffix List is
// what browsers use for exactly this; its rules are bundled in
// `public_suffix_list.g.dart` (see `tool/gen_public_suffix_list.dart`).
//
// The matching is the list's own published algorithm
// (https://publicsuffix.org/list/ — "Formal Algorithm"): exception rules
// (`!www.ck`) win, otherwise the longest matching rule, a wildcard (`*.ck`)
// matching exactly one label; with no match, the last label (the implicit
// `*` rule).

import 'public_suffix_list.g.dart';

class PublicSuffixList {
  /// Parses rules in the list's format, one per line.
  factory PublicSuffixList.parse(String rules) {
    final normal = <String>{};
    final wildcards = <String>{};
    final exceptions = <String>{};
    for (final raw in rules.split('\n')) {
      final rule = raw.trim().toLowerCase();
      if (rule.isEmpty || rule.startsWith('//')) continue;
      if (rule.startsWith('!')) {
        exceptions.add(rule.substring(1));
      } else if (rule.startsWith('*.')) {
        wildcards.add(rule.substring(2));
      } else {
        normal.add(rule);
      }
    }
    return PublicSuffixList._(normal, wildcards, exceptions);
  }

  PublicSuffixList._(this._normal, this._wildcards, this._exceptions);

  /// The bundled list. Parsed on first use — ten thousand short lines,
  /// a few milliseconds, once per process.
  static final PublicSuffixList bundled = PublicSuffixList.parse(
    kPublicSuffixRules,
  );

  final Set<String> _normal;

  /// `*.ck` is stored as `ck`: it matches any ONE label in front of it.
  final Set<String> _wildcards;

  /// `!www.ck` is stored as `www.ck`.
  final Set<String> _exceptions;

  /// The public suffix of [domain]: `co.uk` for `news.example.co.uk`.
  /// [domain] is a host name; case and a leading or trailing dot are
  /// ignored.
  String publicSuffixOf(String domain) {
    final labels = _normalise(domain).split('.');
    // An exception rule beats every other rule, whatever its length, and
    // the suffix is that rule minus its first label.
    for (var i = 0; i < labels.length; i++) {
      if (_exceptions.contains(labels.skip(i).join('.'))) {
        return labels.skip(i + 1).join('.');
      }
    }
    // Longest first, so the first match is the prevailing rule.
    for (var i = 0; i < labels.length; i++) {
      final candidate = labels.skip(i).join('.');
      if (_normal.contains(candidate)) return candidate;
      if (i + 1 < labels.length &&
          _wildcards.contains(labels.skip(i + 1).join('.'))) {
        return candidate;
      }
    }
    return labels.last;
  }

  /// Whether [domain] is itself a public suffix — a place anyone can
  /// register under, not a site.
  bool isPublicSuffix(String domain) {
    final d = _normalise(domain);
    return d.isNotEmpty && publicSuffixOf(d) == d;
  }

  static String _normalise(String domain) {
    var d = domain.trim().toLowerCase();
    while (d.startsWith('.')) {
      d = d.substring(1);
    }
    while (d.endsWith('.')) {
      d = d.substring(0, d.length - 1);
    }
    return d;
  }
}
