// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Guards outbound HTTP made on behalf of untrusted plugin JS.
//
// Community plugins are third-party code. Before any Dio call we make
// for them we reject:
//   - non-http(s) schemes (file:, data:, ftp:, …) — local-file
//     exfiltration / scheme abuse
//   - loopback / private / link-local hosts — SSRF into localhost, the
//     LAN, or cloud metadata (169.254.169.254)
// and we strip dangerous request headers + cap response size.
//
// The lexical check reads literal IPs and names; `resolvedHostRejectionReason`
// adds DNS, `guarded_fetch.dart` re-runs both on every redirect hop, and
// `vetted_connection.dart` makes the connection use the answer that was
// checked.

import 'dart:io';

/// Max bytes accepted for a single plugin HTTP response body. Bodies are
/// buffered as String, so an unbounded/hostile endpoint could otherwise
/// exhaust memory. 16 MB is far above any real novel page/chapter/manifest.
const int kMaxPluginResponseBytes = 16 * 1024 * 1024;

/// Returns `null` when [rawUrl] is safe for a plugin to fetch, otherwise
/// a short human-readable reason it was rejected.
/// [trustedHosts] are hosts the USER named themselves — today, the host
/// of a repository URL they typed. They are exempt from the private /
/// loopback rule and nothing else.
///
/// That rule exists to stop third-party JS reaching the LAN, which is a
/// different situation from a reader deliberately self-hosting a repo on
/// one. Without this exemption the app contradicted itself: a manifest
/// on a LAN address fetched fine (deliberately unguarded, same reason),
/// while the `plugin.js` sitting beside it — relative, so the same host —
/// was refused. The repo could be added and browsed but nothing in it
/// could ever be installed.
///
/// The scheme rule still applies: typing a URL vouches for a HOST, never
/// for `file:` or `data:`. A redirect to any OTHER host is still checked
/// in full, so a trusted repo cannot bounce the app onto 169.254.169.254.
String? pluginUrlRejectionReason(
  String rawUrl, {
  Set<String> trustedHosts = const {},
}) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null) return 'Malformed URL';
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    return 'Blocked URL scheme "$scheme" (only http/https allowed)';
  }
  final host = uri.host.toLowerCase();
  if (host.isEmpty) return 'URL has no host';
  if (_isBlockedHost(host) && !trustedHosts.contains(host)) {
    return 'Blocked host "$host" (loopback / private / link-local)';
  }
  return null;
}

/// The host of a URL the USER named, as a set to hand to
/// [pluginUrlRejectionReason] or `guardedFetch`.
///
/// Everything a repository serves — the manifest, `plugin.js`, the icon
/// beside them — sits on the host the user typed when they added it, so
/// every fetch derived from that repo trusts the same one. Deriving it
/// in one place stops what already happened once: `codeUrl` was granted
/// the exemption and the icon fetch beside it was not, so a self-hosted
/// repo installed and then showed no icon.
Set<String> trustedHostsFor(String? userSuppliedUrl) {
  if (userSuppliedUrl == null) return const {};
  final host = Uri.tryParse(userSuppliedUrl.trim())?.host.toLowerCase();
  return (host == null || host.isEmpty) ? const {} : {host};
}

/// Convenience boolean form of [pluginUrlRejectionReason].
bool isSafePluginUrl(String rawUrl) => pluginUrlRejectionReason(rawUrl) == null;

/// Resolves a hostname for the guard — both its early check here and the
/// connection `vetted_connection.dart` opens from the same answer. Swapped
/// for a fake in tests so the suite never touches real DNS; production
/// code must not reassign it.
Future<List<InternetAddress>> Function(String host) hostLookup =
    InternetAddress.lookup;

/// The DNS half of the guard. Returns a rejection reason when [rawUrl]'s
/// host RESOLVES to a blocked address, else null.
///
/// [pluginUrlRejectionReason] is lexical: it reads the URL text and
/// parses literal IPs. On its own it waved through any NAME that resolves
/// to loopback or the LAN — `127.0.0.1.nip.io`, `localtest.me`, or a
/// domain someone simply points at 192.168.x.x — and Dio then resolved it
/// and connected to the internal address. Those need no attacker
/// infrastructure at all; they are public wildcard DNS.
///
/// Rejects if ANY returned address is blocked, not just the first: with
/// several records, which one the OS connects to is not ours to predict.
///
/// A lookup that FAILS returns null rather than rejecting. That is safe,
/// not lax: `HttpClient` resolves through the same OS resolver, so a name
/// that cannot be resolved here cannot be connected to there either, and
/// the request then fails with an honest network error instead of a
/// misleading "blocked host".
///
/// This check is the early, readable refusal. It cannot by itself stop
/// DNS rebinding — a name answering this lookup with a public address and
/// the connection's own lookup a moment later with a private one. That is
/// closed where the socket is opened: `vetted_connection.dart` looks the
/// host up once more, refuses a blocked answer, and connects to exactly
/// the addresses it checked.
Future<String?> resolvedHostRejectionReason(
  String rawUrl, {
  Set<String> trustedHosts = const {},
}) async {
  final host = Uri.tryParse(rawUrl.trim())?.host.toLowerCase() ?? '';
  if (host.isEmpty || trustedHosts.contains(host)) return null;
  // RFC 6761 special-use names that never resolve publicly. Skipping
  // them is correct, not a gap: nothing can be reached through them.
  if (host.endsWith('.test') ||
      host.endsWith('.example') ||
      host.endsWith('.invalid')) {
    return null;
  }
  final List<InternetAddress> addresses;
  try {
    addresses = await hostLookup(host);
  } catch (_) {
    return null;
  }
  for (final address in addresses) {
    if (_isBlockedHost(address.address)) {
      return 'Blocked host "$host": it resolves to ${address.address} '
          '(loopback / private / link-local)';
    }
  }
  return null;
}

/// Whether a resolved [address] is one plugin traffic may not reach:
/// loopback, private, link-local or unspecified — the same rule
/// [pluginUrlRejectionReason] applies to a literal IP in a URL.
bool isBlockedAddress(InternetAddress address) =>
    _isBlockedHost(address.address);

bool _isBlockedHost(String host) {
  if (host == 'localhost' || host.endsWith('.localhost')) return true;

  // IPv6 (strip the [...] Uri.host keeps for bracketed literals).
  final v6 = host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;
  if (v6.contains(':')) {
    // Parse to RAW BYTES rather than matching the text. A string compare
    // against '::1' only catches ONE of the many legal spellings of IPv6
    // loopback — `[0:0:0:0:0:0:0:1]`, `[::0001]` and `[::1.0.0.0]`-style
    // forms all denote the same address and previously sailed straight
    // through to localhost. Byte inspection is spelling-independent.
    final parsed = InternetAddress.tryParse(v6);
    if (parsed != null && parsed.type == InternetAddressType.IPv6) {
      final b = parsed.rawAddress; // 16 bytes
      // ::1 (loopback) and :: (unspecified) — all-zero except a final 1.
      final leadingZero = b.take(15).every((x) => x == 0);
      if (leadingZero && (b[15] == 1 || b[15] == 0)) return true;
      // IPv4-mapped ::ffff:a.b.c.d and IPv4-compatible ::a.b.c.d — reuse
      // the v4 rules on the embedded octets.
      final v4Mapped =
          b.take(10).every((x) => x == 0) && b[10] == 0xFF && b[11] == 0xFF;
      final v4Compat = b.take(12).every((x) => x == 0);
      if (v4Mapped || v4Compat) {
        return _isBlockedIpv4([b[12], b[13], b[14], b[15]]);
      }
      if ((b[0] & 0xFE) == 0xFC) return true; // fc00::/7 unique-local
      if (b[0] == 0xFE && (b[1] & 0xC0) == 0x80) return true; // fe80::/10
      return false;
    }
    // Unparseable as IPv6 — fall back to the conservative text checks so a
    // malformed-but-routable literal isn't waved through.
    final lower = v6.toLowerCase();
    if (lower == '::1' || lower == '::') return true;
    if (lower.startsWith('fc') || lower.startsWith('fd')) return true; // ULA
    if (lower.startsWith('fe8') ||
        lower.startsWith('fe9') ||
        lower.startsWith('fea') ||
        lower.startsWith('feb')) {
      return true; // link-local fe80::/10
    }
    final lastColon = lower.lastIndexOf(':');
    final tail = lastColon >= 0 ? lower.substring(lastColon + 1) : lower;
    if (tail.contains('.')) {
      final o = _parseDottedIpv4(tail);
      if (o != null) return _isBlockedIpv4(o);
    }
    return true; // unknown IPv6-ish shape → refuse rather than allow
  }

  // Whole-host integer / hex IPv4 (e.g. 2130706433, 0x7f000001) — these
  // bypass a naive dotted-decimal check but the OS resolver expands them
  // to loopback/private addresses.
  final whole = _parseWholeHostIp(host);
  if (whole != null) return _isBlockedIpv4(whole);

  // Dotted IPv4 — parse each octet in its radix (a leading `0x` part is
  // hex, a leading `0` part is octal) so `0177.0.0.1` / `0x7f.0.0.1`
  // can't sneak past as "not 127". Non-numeric dotted hosts (real
  // hostnames, incl. all-hex ones like `dead.beef`) return null here and
  // fall through as allowed.
  if (host.contains('.')) {
    final o = _parseDottedIpv4(host);
    if (o != null) return _isBlockedIpv4(o);
  }
  return false;
}

/// Range check over 4 octets (0..255 each).
bool _isBlockedIpv4(List<int> o) {
  if (o.length != 4 || o.any((n) => n < 0 || n > 255)) return true;
  if (o[0] == 127) return true; // loopback 127.0.0.0/8
  if (o[0] == 10) return true; // 10.0.0.0/8
  if (o[0] == 192 && o[1] == 168) return true; // 192.168.0.0/16
  if (o[0] == 172 && o[1] >= 16 && o[1] <= 31) return true; // 172.16/12
  if (o[0] == 169 && o[1] == 254) return true; // link-local + metadata
  if (o[0] == 0) return true; // 0.0.0.0/8
  return false;
}

/// Parses a single integer in its prefix radix: `0x..` hex, `0..` octal,
/// else decimal. Returns null on any non-numeric content.
int? _parseRadix(String s) {
  if (s.isEmpty) return null;
  if (s.startsWith('0x') || s.startsWith('0X')) {
    return int.tryParse(s.substring(2), radix: 16);
  }
  if (s.length > 1 && s.startsWith('0')) {
    return int.tryParse(s.substring(1), radix: 8);
  }
  return int.tryParse(s);
}

/// Parses a dotted IPv4 (exactly 4 octets, each in its own radix) to
/// `[o0,o1,o2,o3]`, or null if it isn't a clean 4-octet numeric address.
List<int>? _parseDottedIpv4(String host) {
  final parts = host.split('.');
  if (parts.length != 4) return null;
  final o = <int>[];
  for (final p in parts) {
    final n = _parseRadix(p);
    if (n == null || n < 0 || n > 255) return null;
    o.add(n);
  }
  return o;
}

/// Parses a whole-host 32-bit IPv4 written as a single decimal or hex
/// integer (no dots) into octets, or null when [host] isn't that form.
List<int>? _parseWholeHostIp(String host) {
  final isHex = host.startsWith('0x') || host.startsWith('0X');
  final isDec = RegExp(r'^\d+$').hasMatch(host);
  if (!isHex && !isDec) return null;
  final n = isHex
      ? int.tryParse(host.substring(2), radix: 16)
      : int.tryParse(host);
  if (n == null || n < 0 || n > 0xFFFFFFFF) return null;
  return [(n >> 24) & 0xFF, (n >> 16) & 0xFF, (n >> 8) & 0xFF, n & 0xFF];
}

/// Strips dangerous plugin-supplied request headers:
///   - any name/value containing CR or LF (header / request-smuggling
///     injection)
///   - headers a plugin must never set itself (`Host`, `Content-Length`)
/// Returns `null` when nothing safe remains (so Dio uses its defaults).
Map<String, dynamic>? sanitizePluginHeaders(Map<String, dynamic>? headers) {
  if (headers == null) return null;
  const blocked = {'host', 'content-length'};
  final clean = <String, dynamic>{};
  headers.forEach((k, v) {
    if (k.contains('\r') || k.contains('\n')) return;
    if (blocked.contains(k.toLowerCase())) return;
    final vs = v?.toString() ?? '';
    if (vs.contains('\r') || vs.contains('\n')) return;
    clean[k] = v;
  });
  return clean.isEmpty ? null : clean;
}
