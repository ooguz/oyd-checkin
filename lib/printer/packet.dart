import 'dart:async';
import 'dart:typed_data';

/// One NIIMBOT protocol frame:
/// `55 55 | cmd | len | data… | xor(cmd, len, data…) | AA AA`.
class NiimbotPacket {
  NiimbotPacket(this.command, List<int> data) : data = Uint8List.fromList(data);

  final int command;
  final Uint8List data;

  Uint8List toBytes() {
    if (data.length > 0xFF) {
      throw ArgumentError('Packet data too large for 8-bit length (${data.length} > 255)');
    }
    final out = Uint8List(data.length + 7);
    out[0] = 0x55;
    out[1] = 0x55;
    out[2] = command;
    out[3] = data.length;
    out.setRange(4, 4 + data.length, data);
    var cks = command ^ data.length;
    for (final b in data) {
      cks ^= b;
    }
    out[4 + data.length] = cks;
    out[5 + data.length] = 0xAA;
    out[6 + data.length] = 0xAA;
    return out;
  }

  @override
  String toString() =>
      'NiimbotPacket(0x${command.toRadixString(16)}, [${data.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}])';
}

enum _State { idle, started, cmd, len, payload, checksum, end1, end2 }

/// Reassembles frames from an arbitrary byte stream (BLE notifications may
/// split or merge frames). Corrupt frames are dropped and the reader
/// resynchronises on the next `55 55` header.
class PacketReader {
  final _controller = StreamController<NiimbotPacket>.broadcast(sync: true);

  _State _state = _State.idle;
  int _cmd = 0;
  int _len = 0;
  final _payload = <int>[];

  Stream<NiimbotPacket> get packets => _controller.stream;

  void add(List<int> chunk) {
    for (final c in chunk) {
      _step(c & 0xFF);
    }
  }

  void _reset([int? c]) {
    _state = _State.idle;
    // A stray 0x55 may be the start of the next frame.
    if (c == 0x55) _state = _State.started;
  }

  void _step(int c) {
    switch (_state) {
      case _State.idle:
        if (c == 0x55) _state = _State.started;
      case _State.started:
        _state = c == 0x55 ? _State.cmd : _State.idle;
      case _State.cmd:
        _cmd = c;
        _state = _State.len;
      case _State.len:
        _len = c;
        _payload.clear();
        _state = _len == 0 ? _State.checksum : _State.payload;
      case _State.payload:
        _payload.add(c);
        if (_payload.length == _len) _state = _State.checksum;
      case _State.checksum:
        var cks = _cmd ^ _len;
        for (final b in _payload) {
          cks ^= b;
        }
        if (cks != c) return _reset(c);
        _state = _State.end1;
      case _State.end1:
        if (c != 0xAA) return _reset(c);
        _state = _State.end2;
      case _State.end2:
        if (c != 0xAA) return _reset(c);
        _state = _State.idle;
        _controller.add(NiimbotPacket(_cmd, List.of(_payload)));
    }
  }

  Future<void> close() => _controller.close();
}
