/// Collects characters typed by a keyboard-wedge scanner (Zebra DataWedge
/// keystroke output, Bluetooth HID scanners) into whole codes. Pure Dart.
class WedgeAssembler {
  WedgeAssembler({
    this.interKeyTimeout = const Duration(milliseconds: 150),
    this.minLength = 4,
  });

  /// A longer pause between characters starts a new code (human typing).
  final Duration interKeyTimeout;

  /// Shorter input is ignored.
  final int minLength;

  final _buf = StringBuffer();
  DateTime? _last;

  String? onCharacter(String ch, DateTime t) {
    final last = _last;
    if (last != null && t.difference(last) > interKeyTimeout) _buf.clear();
    _buf.write(ch);
    _last = t;
    return null;
  }

  /// Enter/Tab: returns the code if long enough, and always clears the buffer.
  String? onTerminator(DateTime t) {
    final last = _last;
    final stale = last == null || t.difference(last) > interKeyTimeout;
    final code = _buf.toString();
    _buf.clear();
    _last = null;
    if (stale || code.length < minLength) return null;
    return code;
  }
}
