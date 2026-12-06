import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

/// One reply from a Zebra printer.
sealed class ZebraReply {}

/// One `~HS` line: the text between STX (0x02) and ETX (0x03).
class HsFrame extends ZebraReply {
  HsFrame(this.line);
  final String line;
}

/// An SGD `getvar` answer: the text between double quotes.
class SgdValue extends ZebraReply {
  SgdValue(this.value);
  final String value;
}

/// Reassembles replies from arbitrarily chunked bytes. Bytes outside a
/// frame or a quoted value (CR/LF, noise) are ignored.
class ZebraReader {
  final _out = StreamController<ZebraReply>.broadcast(sync: true);
  final _buf = <int>[];
  int? _open; // 0x02 or 0x22 while inside a frame/value

  Stream<ZebraReply> get replies => _out.stream;

  void add(Uint8List chunk) {
    for (final b in chunk) {
      final open = _open;
      if (open == null) {
        if (b == 0x02 || b == 0x22) {
          _open = b;
          _buf.clear();
        }
        continue;
      }
      final close = open == 0x02 ? 0x03 : 0x22;
      if (b == close) {
        final text = latin1.decode(_buf);
        _out.add(open == 0x02 ? HsFrame(text) : SgdValue(text));
        _open = null;
        _buf.clear();
      } else if (open == 0x02 && b == 0x02) {
        _buf.clear(); // a new frame started before the old one closed
      } else {
        _buf.add(b);
      }
    }
  }
}
