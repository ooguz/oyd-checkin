import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../pretix/models.dart';

/// Pretix device token lives only here (Keychain / Android Keystore).
class CredentialStore {
  CredentialStore([FlutterSecureStorage? storage])
      : _s = storage ?? const FlutterSecureStorage();

  static const _key = 'pretix_device';
  final FlutterSecureStorage _s;

  Future<DeviceCredentials?> read() async {
    final raw = await _s.read(key: _key);
    if (raw == null) return null;
    try {
      return DeviceCredentials.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> write(DeviceCredentials c) => _s.write(key: _key, value: jsonEncode(c.toJson()));

  Future<void> clear() => _s.delete(key: _key);
}
