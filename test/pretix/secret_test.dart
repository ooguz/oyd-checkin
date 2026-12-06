import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/pretix/secret.dart';

void main() {
  test('plain secret unchanged, trimmed', () {
    expect(normalizeSecret('  abc123  '), 'abc123');
  });

  test('secret from URL query secret', () {
    expect(normalizeSecret('https://kayit.example.org/t/?secret=xyz789'), 'xyz789');
  });

  test('secret from URL query p', () {
    expect(normalizeSecret('https://x/y?p=abc123'), 'abc123');
  });

  test('secret from URL last path segment', () {
    expect(normalizeSecret('https://x/org/ev/ticket/abcdefghijkl1234/'), 'abcdefghijkl1234');
  });

  test('URL without usable part is returned as-is', () {
    expect(normalizeSecret('https://oyd.org.tr/'), 'https://oyd.org.tr/');
  });

  test('empty input yields empty string', () {
    expect(normalizeSecret('   '), '');
  });

  test('setup handshake parsed', () {
    final h = parseSetupHandshake(
        '{"handshake_version": 1, "url": "https://kayit.oyd.org.tr/", "token": "kpp4jn8g2ynzonp6"}');
    expect(h, isNotNull);
    expect(h!.url, 'https://kayit.oyd.org.tr');
    expect(h.token, 'kpp4jn8g2ynzonp6');
  });

  test('setup handshake rejects http url and wrong version', () {
    expect(parseSetupHandshake('{"handshake_version": 1, "url": "http://x", "token": "t"}'), isNull);
    expect(parseSetupHandshake('{"handshake_version": 2, "url": "https://x", "token": "t"}'), isNull);
    expect(parseSetupHandshake('{"handshake_version": 1, "url": "https://x", "token": ""}'), isNull);
  });

  test('setup handshake rejects non-JSON', () {
    expect(parseSetupHandshake('abc123'), isNull);
    expect(parseSetupHandshake('[1,2]'), isNull);
  });
}
