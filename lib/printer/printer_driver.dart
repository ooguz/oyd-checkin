import 'b1_printer.dart';
import 'raster.dart';
import 'transport.dart';

/// One connected printer of any kind, as [PrinterConnectionManager] drives it.
abstract interface class PrinterDriver {
  /// First exchange after the link is up (B1: negotiate; Zebra: status).
  Future<void> open();

  /// True if the printer answered in time.
  Future<bool> heartbeat();

  /// Prints [bmp]; returns only once the printer confirmed the job.
  Future<void> print(LabelBitmap bmp,
      {required int copies, required int density, required int labelType, required int shiftDots});

  /// Emits `false` when the link drops.
  Stream<bool> get connected;

  Future<void> close();
}

/// NIIMBOT B1 over a [NiimbotTransport] (BLE).
class B1Driver implements PrinterDriver {
  B1Driver(this._t, {PrinterTimings timings = const PrinterTimings()})
      : _p = B1Printer(_t, timings: timings);

  final NiimbotTransport _t;
  final B1Printer _p;

  @override
  Future<void> open() async {
    try {
      await _p.negotiate();
    } on PrinterTimeout {
      // Some firmware may not answer 0xC1; printing still works.
    }
  }

  @override
  Future<bool> heartbeat() => _p.heartbeat();

  @override
  Future<void> print(LabelBitmap bmp,
          {required int copies, required int density, required int labelType, required int shiftDots}) =>
      _p.print(bmp, copies: copies, density: density, labelType: labelType);

  @override
  Stream<bool> get connected => _t.connected;

  @override
  Future<void> close() => _t.close();
}
