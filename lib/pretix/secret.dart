import 'dart:convert';

import 'models.dart';

/// Turns a scanned value into a Pretix ticket secret. Port of desktop
/// parse_secret.normalize_secret: plain values pass through; for URLs the
/// `secret`, `p` or `code` query parameter wins, then a long alphanumeric
/// last path segment.
String normalizeSecret(String raw) {
  final s = raw.trim();
  if (s.isEmpty || !s.contains('://')) return s;
  final uri = Uri.tryParse(s);
  if (uri == null) return s;
  for (final key in const ['secret', 'p', 'code']) {
    final v = uri.queryParameters[key]?.trim();
    if (v != null && v.isNotEmpty) return v;
  }
  final segs = uri.pathSegments.where((p) => p.isNotEmpty).toList();
  if (segs.isNotEmpty) {
    final last = segs.last;
    if (last.length >= 12 && RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(last) &&
        RegExp(r'[A-Za-z0-9]').hasMatch(last)) {
      return last;
    }
  }
  return s;
}

/// Parses a Pretix device setup QR: `{"handshake_version": 1, "url": "https://…", "token": "…"}`.
SetupHandshake? parseSetupHandshake(String raw) {
  Object? j;
  try {
    j = jsonDecode(raw.trim());
  } on FormatException {
    return null;
  }
  if (j is! Map) return null;
  if (j['handshake_version'] != 1) return null;
  final url = j['url'];
  final token = j['token'];
  if (url is! String || token is! String) return null;
  if (!url.startsWith('https://') || token.trim().isEmpty) return null;
  var u = url.trim();
  while (u.endsWith('/')) {
    u = u.substring(0, u.length - 1);
  }
  return SetupHandshake(url: u, token: token.trim());
}
