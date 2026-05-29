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
// Host analysis is best-effort literal-IP / name matching (no DNS
// resolution here); redirects must be re-validated by the caller.

/// Max bytes accepted for a single plugin HTTP response body. Bodies are
/// buffered as String, so an unbounded/hostile endpoint could otherwise
/// exhaust memory. 16 MB is far above any real novel page/chapter/manifest.
const int kMaxPluginResponseBytes = 16 * 1024 * 1024;

/// Returns `null` when [rawUrl] is safe for a plugin to fetch, otherwise
/// a short human-readable reason it was rejected.
String? pluginUrlRejectionReason(String rawUrl) {
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null) return 'Malformed URL';
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    return 'Blocked URL scheme "$scheme" (only http/https allowed)';
  }
  final host = uri.host.toLowerCase();
  if (host.isEmpty) return 'URL has no host';
  if (_isBlockedHost(host)) {
    return 'Blocked host "$host" (loopback / private / link-local)';
  }
  return null;
}

/// Convenience boolean form of [pluginUrlRejectionReason].
bool isSafePluginUrl(String rawUrl) => pluginUrlRejectionReason(rawUrl) == null;

bool _isBlockedHost(String host) {
  if (host == 'localhost' || host.endsWith('.localhost')) return true;

  // IPv6 (strip the [...] Uri.host keeps for bracketed literals).
  final v6 = host.startsWith('[') && host.endsWith(']')
      ? host.substring(1, host.length - 1)
      : host;
  if (v6.contains(':')) {
    final lower = v6.toLowerCase();
    if (lower == '::1') return true; // loopback
    if (lower.startsWith('fc') || lower.startsWith('fd')) return true; // ULA
    if (lower.startsWith('fe8') ||
        lower.startsWith('fe9') ||
        lower.startsWith('fea') ||
        lower.startsWith('feb')) {
      return true; // link-local fe80::/10
    }
    return false;
  }

  // IPv4 literal.
  final parts = host.split('.');
  if (parts.length == 4 && parts.every((p) => int.tryParse(p) != null)) {
    final o = parts.map(int.parse).toList();
    if (o.any((n) => n < 0 || n > 255)) return true; // malformed → reject
    if (o[0] == 127) return true; // loopback 127.0.0.0/8
    if (o[0] == 10) return true; // 10.0.0.0/8
    if (o[0] == 192 && o[1] == 168) return true; // 192.168.0.0/16
    if (o[0] == 172 && o[1] >= 16 && o[1] <= 31) return true; // 172.16/12
    if (o[0] == 169 && o[1] == 254) return true; // link-local + metadata
    if (o[0] == 0) return true; // 0.0.0.0/8
    return false;
  }
  return false;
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
