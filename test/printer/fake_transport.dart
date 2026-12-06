import 'dart:async';
import 'dart:typed_data';

import 'package:oyd_checkin/printer/b1_commands.dart';
import 'package:oyd_checkin/printer/packet.dart';
import 'package:oyd_checkin/printer/transport.dart';

/// Simulated B1: decodes written frames and answers like the real printer.
class FakeB1 implements NiimbotTransport {
  FakeB1() {
    _reader.packets.listen(_onPacket);
  }

  final _reader = PacketReader();
  final _incoming = StreamController<Uint8List>.broadcast();
  final _connected = StreamController<bool>.broadcast();

  /// Every packet the host wrote, in order.
  final sent = <NiimbotPacket>[];

  /// Reply `[0x00]` (busy NAK) to this many 0x21 requests first.
  int nakDensity = 0;

  /// Stop answering anything once this command has been received.
  int? silentAfter;

  /// Drop the connection when this command is received.
  int? disconnectOn;

  /// Never answer anything (connected but unresponsive printer).
  bool mute = false;

  int connectResult = 1;
  int _page = 0;
  bool _silent = false;
  bool closed = false;

  List<int> get commands => sent.map((p) => p.command).toList();

  @override
  Stream<Uint8List> get incoming => _incoming.stream;

  @override
  Stream<bool> get connected => _connected.stream;

  @override
  Future<void> write(Uint8List bytes) async {
    if (closed) throw StateError('closed');
    _reader.add(bytes);
  }

  @override
  Future<void> close() async {
    closed = true;
  }

  void dropConnection() {
    closed = true;
    _connected.add(false);
  }

  void _reply(int cmd, List<int> data) {
    scheduleMicrotask(() => _incoming.add(NiimbotPacket(cmd, data).toBytes()));
  }

  void _onPacket(NiimbotPacket p) {
    sent.add(p);
    if (disconnectOn == p.command) {
      dropConnection();
      return;
    }
    if (_silent || mute) return;
    if (silentAfter == p.command) _silent = true;
    switch (p.command) {
      case 0x21:
        if (nakDensity > 0) {
          nakDensity--;
          _reply(0x31, [0]);
        } else {
          _reply(0x31, [1]);
        }
      case 0x01:
        _page = 0;
        _reply(0x02, [1]);
      case 0xA3:
        _page++;
        _reply(0xB3, [(_page >> 8) & 0xFF, _page & 0xFF, 100, 100]);
      case 0xC1:
        _reply(0xC2, [connectResult]);
      case 0xDC:
        _reply(0xDE, [0, 0, 0, 0]);
      default:
        final resp = B1Commands.responseFor[p.command];
        if (resp != null) _reply(resp, [1]);
    }
    if (_silent) return;
  }
}
