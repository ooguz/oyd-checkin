// BLE characteristic discovery follows niimbluelib bluetooth_impl.ts
// (MIT, Copyright (c) 2024 MultiMote): skip 16-bit services and pick the
// first characteristic that supports both notify and write-without-response.

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'transport.dart';

/// Advertised NIIMBOT service UUID (niimbluelib BleDefaultConfiguration).
const niimbotServiceUuid = 'e7810a71-73ae-499d-8c15-faa9aef0c3f2';

class DiscoveredPrinter {
  const DiscoveredPrinter({required this.id, required this.name, required this.rssi});
  final String id;
  final String name;
  final int rssi;
}

class BleScanner {
  /// Scans for NIIMBOT printers: advertised service or a name starting with `B1`.
  Stream<List<DiscoveredPrinter>> scan({Duration timeout = const Duration(seconds: 8)}) async* {
    await FlutterBluePlus.adapterState
        .where((s) => s == BluetoothAdapterState.on)
        .first
        .timeout(const Duration(seconds: 5));
    final svc = Guid(niimbotServiceUuid);
    await FlutterBluePlus.startScan(timeout: timeout);
    yield* FlutterBluePlus.scanResults.map((results) => [
          for (final r in results)
            if (r.advertisementData.serviceUuids.contains(svc) ||
                r.device.platformName.toUpperCase().startsWith('B1') ||
                r.advertisementData.advName.toUpperCase().startsWith('B1'))
              DiscoveredPrinter(
                id: r.device.remoteId.str,
                name: r.device.platformName.isNotEmpty
                    ? r.device.platformName
                    : r.advertisementData.advName,
                rssi: r.rssi,
              ),
        ]);
  }

  Future<void> stop() => FlutterBluePlus.stopScan();
}

class BleNiimbotTransport implements NiimbotTransport {
  BleNiimbotTransport._(this._device, this._char);

  final BluetoothDevice _device;
  final BluetoothCharacteristic _char;
  final _incoming = StreamController<Uint8List>.broadcast();
  final _connected = StreamController<bool>.broadcast();
  final _subs = <StreamSubscription<dynamic>>[];

  String get deviceName => _device.platformName;
  String get characteristicUuid => _char.uuid.str128;
  int get mtu => _device.mtuNow;

  static Future<BleNiimbotTransport> connect(String deviceId,
      {Duration timeout = const Duration(seconds: 10)}) async {
    final device = BluetoothDevice.fromId(deviceId);
    await device.connect(timeout: timeout, mtu: Platform.isAndroid ? 247 : null);
    final services = await device.discoverServices();
    BluetoothCharacteristic? found;
    for (final s in services) {
      if (s.uuid.str.length < 5) continue; // 16-bit standard services
      for (final c in s.characteristics) {
        if (c.properties.notify && c.properties.writeWithoutResponse) {
          found = c;
          break;
        }
      }
      if (found != null) break;
    }
    if (found == null) {
      await device.disconnect();
      throw StateError('No suitable NIIMBOT characteristic found');
    }
    final t = BleNiimbotTransport._(device, found);
    t._subs.add(found.onValueReceived.listen((v) => t._incoming.add(Uint8List.fromList(v))));
    t._subs.add(device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) t._connected.add(false);
      if (s == BluetoothConnectionState.connected) t._connected.add(true);
    }));
    await found.setNotifyValue(true);
    return t;
  }

  @override
  Stream<Uint8List> get incoming => _incoming.stream;

  @override
  Stream<bool> get connected => _connected.stream;

  @override
  Future<void> write(Uint8List bytes) async {
    final max = (_device.mtuNow - 3).clamp(20, 512);
    for (var i = 0; i < bytes.length; i += max) {
      final end = (i + max).clamp(0, bytes.length);
      await _char.write(bytes.sublist(i, end), withoutResponse: true);
    }
  }

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _device.disconnect();
  }
}
