import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/printer/packet.dart';

import 'test_util.dart';

void main() {
  test('toBytes matches desktop golden frames', () {
    final g = loadGolden();
    expect(hex(NiimbotPacket(0x21, [3]).toBytes()), g['density3']);
    expect(hex(NiimbotPacket(0x23, [1]).toBytes()), g['labelType1']);
    expect(hex(NiimbotPacket(0x13, [0x00, 0xF0, 0x01, 0x80, 0x00, 0x01]).toBytes()),
        g['pageSize240x384x1']);
    expect(hex(NiimbotPacket(0x84, [0x00, 0x0A, 0x05]).toBytes()), g['emptyRows10x5']);
  });

  Future<List<NiimbotPacket>> feed(List<List<int>> chunks) async {
    final reader = PacketReader();
    final out = <NiimbotPacket>[];
    final sub = reader.packets.listen(out.add);
    for (final c in chunks) {
      reader.add(c);
    }
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    return out;
  }

  test('reader reassembles packet split across chunks', () async {
    final bytes = NiimbotPacket(0x31, [1]).toBytes();
    final got = await feed([bytes.sublist(0, 3), bytes.sublist(3)]);
    expect(got, hasLength(1));
    expect(got.single.command, 0x31);
    expect(got.single.data, [1]);
  });

  test('reader emits two packets from one chunk', () async {
    final a = NiimbotPacket(0x31, [1]).toBytes();
    final b = NiimbotPacket(0xB3, [0, 1, 100, 100]).toBytes();
    final got = await feed([
      [...a, ...b]
    ]);
    expect(got.map((p) => p.command), [0x31, 0xB3]);
    expect(got[1].data, [0, 1, 100, 100]);
  });

  test('reader drops bad checksum and resyncs on next frame', () async {
    final bad = NiimbotPacket(0x31, [1]).toBytes();
    bad[5] ^= 0xFF; // corrupt checksum
    final good = NiimbotPacket(0x33, [1]).toBytes();
    final got = await feed([
      [0x00, 0x12, ...bad, ...good]
    ]);
    expect(got.map((p) => p.command), [0x33]);
  });

  test('data over 255 bytes throws', () {
    expect(() => NiimbotPacket(0x85, List.filled(256, 0)).toBytes(), throwsArgumentError);
  });
}
