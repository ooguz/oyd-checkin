import 'dart:convert';
import 'dart:io';

/// One printed label. JSON keys match the desktop app's ~/print.log plus
/// `reprint`, `lookup`, `device_name`, `printer_name`.
class PrintLogEntry {
  const PrintLogEntry({
    required this.name,
    required this.seq,
    required this.source,
    this.eventSlug,
    this.orderCode,
    this.positionId,
    required this.copies,
    required this.reprint,
    this.lookup,
    this.deviceName,
    this.printerName,
  });

  final String name;
  final int seq;
  final String source; // 'pretix' | 'manual'
  final String? eventSlug;
  final String? orderCode;
  final int? positionId;
  final int copies;
  final bool reprint;
  final String? lookup; // 'scan' | 'search'
  final String? deviceName;
  final String? printerName;

  static String _ts(DateTime t) {
    final u = t.toUtc();
    String p(int v) => v.toString().padLeft(2, '0');
    return '${u.year}-${p(u.month)}-${p(u.day)}T${p(u.hour)}:${p(u.minute)}:${p(u.second)}Z';
  }

  Map<String, dynamic> toJson(DateTime ts) => {
        'ts': _ts(ts),
        'name': name,
        'seq': seq,
        'source': source,
        'pretix_event_slug': eventSlug,
        'pretix_order_code': orderCode,
        'pretix_position_id': positionId,
        'label_copies': copies,
        'reprint': reprint,
        'lookup': lookup,
        'device_name': deviceName,
        'printer_name': printerName,
      };
}

/// Append-only JSONL log plus the running sequence number.
class PrintLog {
  PrintLog(this.dir);

  final Directory dir;

  File get file => File('${dir.path}/print.log');
  File get _seqFile => File('${dir.path}/seq.json');

  /// Returns the next sequence number and persists the increment
  /// (once per print action, whether or not logging is enabled).
  Future<int> nextSeq() async {
    var next = 1;
    if (_seqFile.existsSync()) {
      try {
        final j = jsonDecode(await _seqFile.readAsString());
        if (j is Map && j['next_seq'] is num) next = (j['next_seq'] as num).toInt();
      } on FormatException {
        next = 1;
      }
    }
    if (next < 1) next = 1;
    await dir.create(recursive: true);
    await _seqFile.writeAsString(jsonEncode({'next_seq': next + 1}));
    return next;
  }

  Future<void> append(PrintLogEntry e, {required bool enabled, DateTime? now}) async {
    if (!enabled) return;
    await dir.create(recursive: true);
    await file.writeAsString('${jsonEncode(e.toJson(now ?? DateTime.now()))}\n',
        mode: FileMode.append, flush: true);
  }

  Future<void> clear() async {
    if (file.existsSync()) await file.delete();
  }
}
