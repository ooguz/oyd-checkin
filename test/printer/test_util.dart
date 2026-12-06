import 'dart:convert';
import 'dart:io';

String hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

List<int> unhex(String s) => [
      for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16),
    ];

Map<String, String> loadGolden() {
  final raw = File('test/fixtures/golden_packets.json').readAsStringSync();
  return (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>();
}
