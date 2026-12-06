import 'dart:typed_data';

/// Byte pipe to a NIIMBOT printer (BLE today; USB could be added later).
abstract interface class NiimbotTransport {
  Future<void> write(Uint8List bytes);

  /// Raw bytes from the printer, in arbitrary chunks.
  Stream<Uint8List> get incoming;

  /// Emits `false` when the link drops.
  Stream<bool> get connected;

  Future<void> close();
}
