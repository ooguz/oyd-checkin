import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'b1_printer.dart' show PrinterDisconnected;
import 'transport.dart';

/// A device bonded in Android's Bluetooth settings.
class PairedDevice {
  const PairedDevice({required this.address, required this.name, required this.majorClass});
  final String address;
  final String name;
  final int majorClass;
}

// android.bluetooth.BluetoothClass.Device.Major / BluetoothDevice.DEVICE_TYPE_*
const _majorPhone = 0x0200;
const _majorAudioVideo = 0x0400;
const _typeLeOnly = 2;

/// Classic Bluetooth (RFCOMM/SPP) through the app's own Android bridge
/// (`ClassicBtPlugin.kt`). Android only; keep one instance per app so the
/// platform event stream is listened to once.
class ClassicBt {
  ClassicBt({MethodChannel? methods, EventChannel? events})
      : _methods = methods ?? const MethodChannel('oyd/bt_classic'),
        _events = events ?? const EventChannel('oyd/bt_classic/events');

  final MethodChannel _methods;
  final EventChannel _events;
  Stream<Map<Object?, Object?>>? _stream;

  Stream<Map<Object?, Object?>> get _eventStream =>
      _stream ??= _events.receiveBroadcastStream().map((e) => e as Map<Object?, Object?>).asBroadcastStream();

  /// Bonded devices that could be a printer: phones, audio devices and
  /// LE-only devices are left out.
  Future<List<PairedDevice>> bondedDevices() async {
    final raw = await _methods.invokeListMethod<Map<Object?, Object?>>('bondedDevices') ?? const [];
    return [
      for (final m in raw)
        if (m['type'] != _typeLeOnly && m['majorClass'] != _majorPhone && m['majorClass'] != _majorAudioVideo)
          PairedDevice(
            address: m['address']! as String,
            name: (m['name'] as String?) ?? (m['address']! as String),
            majorClass: (m['majorClass'] as int?) ?? 0,
          ),
    ];
  }

  /// Opens an RFCOMM link to [address]; throws [PlatformException] with code
  /// `connect_failed`, `bt_off`, `bt_unavailable` or `permission`.
  Future<ClassicBtTransport> connect(String address) async {
    final t = ClassicBtTransport._(this, address);
    try {
      await _methods.invokeMethod<void>('connect', {'address': address});
    } catch (_) {
      await t._detach();
      rethrow;
    }
    return t;
  }
}

class ClassicBtTransport implements NiimbotTransport {
  ClassicBtTransport._(this._bt, this.address) {
    _sub = _bt._eventStream.where((e) => e['address'] == address).listen((e) {
      final data = e['data'];
      if (data is Uint8List) _incoming.add(data);
      if (e['connected'] == false) _connected.add(false);
    });
  }

  final ClassicBt _bt;
  final String address;
  final _incoming = StreamController<Uint8List>.broadcast();
  final _connected = StreamController<bool>.broadcast();
  StreamSubscription<Map<Object?, Object?>>? _sub;
  bool _closed = false;

  @override
  Stream<Uint8List> get incoming => _incoming.stream;

  @override
  Stream<bool> get connected => _connected.stream;

  @override
  Future<void> write(Uint8List bytes) async {
    if (_closed) throw PrinterDisconnected('Zebra link closed');
    try {
      await _bt._methods.invokeMethod<void>('write', {'address': address, 'data': bytes});
    } on PlatformException catch (e) {
      throw PrinterDisconnected('Zebra write failed: ${e.message ?? e.code}');
    }
  }

  Future<void> _detach() async {
    _closed = true;
    await _sub?.cancel();
    _sub = null;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    await _detach();
    try {
      await _bt._methods.invokeMethod<void>('close', {'address': address});
    } on PlatformException {
      // already gone
    }
  }
}
