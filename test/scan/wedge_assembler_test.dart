import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/scan/wedge_assembler.dart';

void main() {
  final t0 = DateTime(2026, 12, 6, 10);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  String? type(WedgeAssembler w, String s, {int start = 0, int step = 10}) {
    var t = start;
    for (final ch in s.split('')) {
      w.onCharacter(ch, at(t));
      t += step;
    }
    return w.onTerminator(at(t));
  }

  test('assembles code on Enter', () {
    expect(type(WedgeAssembler(), 'abc123'), 'abc123');
  });

  test('gap over 150ms restarts buffer', () {
    final w = WedgeAssembler();
    w.onCharacter('x', at(0));
    w.onCharacter('y', at(10));
    expect(type(w, 'abcd', start: 310), 'abcd');
  });

  test('shorter than 4 chars ignored', () {
    expect(type(WedgeAssembler(), 'ab'), isNull);
  });

  test('terminator clears buffer', () {
    final w = WedgeAssembler();
    expect(type(w, 'abcd'), 'abcd');
    expect(w.onTerminator(at(500)), isNull);
  });

  test('slow terminator after last char still within timeout is accepted', () {
    final w = WedgeAssembler();
    for (var i = 0; i < 4; i++) {
      w.onCharacter('a', at(i * 10));
    }
    expect(w.onTerminator(at(30 + 100)), 'aaaa');
  });

  test('setup JSON with symbols is kept verbatim', () {
    const json = '{"handshake_version":1,"url":"https://k","token":"x"}';
    expect(type(WedgeAssembler(), json), json);
  });
}
