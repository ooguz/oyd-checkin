import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../label/label_renderer.dart';
import '../printer/printer_ref.dart';

/// Where ticket codes come from (spec §7.11).
enum ScanSource { camera, hardware }

/// User-adjustable settings (spec §7.9). Immutable; change with [copyWith].
class AppSettings {
  const AppSettings({
    this.eventSlug,
    this.eventName,
    this.listIds = const [],
    this.badgeTemplate = '{attendee_name}',
    this.fontSize = 36,
    this.bold = false,
    this.labelWidth = 384,
    this.labelHeight = 240,
    this.density = 3,
    this.labelType = 1,
    this.copies = 1,
    this.verifyBeforePrint = false,
    this.loggingEnabled = true,
    this.printerId,
    this.printerName,
    this.scanSource = ScanSource.camera,
    this.printerKind = PrinterKind.b1,
    this.zebraShiftDots = 0,
  });

  final String? eventSlug;
  final String? eventName;
  final List<int> listIds;
  final String badgeTemplate;
  final int fontSize;
  final bool bold;
  final int labelWidth;
  final int labelHeight;
  final int density;
  final int labelType;
  final int copies;
  final bool verifyBeforePrint;
  final bool loggingEnabled;
  final String? printerId;
  final String? printerName;
  final ScanSource scanSource;
  final PrinterKind printerKind;

  /// Horizontal ZPL label shift (`^LS`) in dots, −100…100 (Zebra only).
  final int zebraShiftDots;

  /// The remembered printer, or null when none is saved or its kind is not
  /// available in this build (a Zebra saved by the Zebra build).
  PrinterRef? printerRef({required bool zebraEnabled}) {
    final id = printerId;
    if (id == null) return null;
    if (printerKind == PrinterKind.zebra && !zebraEnabled) return null;
    return PrinterRef(kind: printerKind, id: id, name: printerName ?? id);
  }

  LabelSpec get labelSpec => LabelSpec(
      width: labelWidth, height: labelHeight, fontSize: fontSize.toDouble(), bold: bold);

  static const _unset = Object();

  AppSettings copyWith({
    Object? eventSlug = _unset,
    Object? eventName = _unset,
    List<int>? listIds,
    String? badgeTemplate,
    int? fontSize,
    bool? bold,
    int? labelWidth,
    int? labelHeight,
    int? density,
    int? labelType,
    int? copies,
    bool? verifyBeforePrint,
    bool? loggingEnabled,
    Object? printerId = _unset,
    Object? printerName = _unset,
    ScanSource? scanSource,
    PrinterKind? printerKind,
    int? zebraShiftDots,
  }) =>
      AppSettings(
        eventSlug: identical(eventSlug, _unset) ? this.eventSlug : eventSlug as String?,
        eventName: identical(eventName, _unset) ? this.eventName : eventName as String?,
        listIds: listIds ?? this.listIds,
        badgeTemplate: badgeTemplate ?? this.badgeTemplate,
        fontSize: fontSize ?? this.fontSize,
        bold: bold ?? this.bold,
        labelWidth: labelWidth ?? this.labelWidth,
        labelHeight: labelHeight ?? this.labelHeight,
        density: density ?? this.density,
        labelType: labelType ?? this.labelType,
        copies: copies ?? this.copies,
        verifyBeforePrint: verifyBeforePrint ?? this.verifyBeforePrint,
        loggingEnabled: loggingEnabled ?? this.loggingEnabled,
        printerId: identical(printerId, _unset) ? this.printerId : printerId as String?,
        printerName: identical(printerName, _unset) ? this.printerName : printerName as String?,
        scanSource: scanSource ?? this.scanSource,
        printerKind: printerKind ?? this.printerKind,
        zebraShiftDots: zebraShiftDots ?? this.zebraShiftDots,
      );

  Map<String, dynamic> toJson() => {
        'eventSlug': eventSlug,
        'eventName': eventName,
        'listIds': listIds,
        'badgeTemplate': badgeTemplate,
        'fontSize': fontSize,
        'bold': bold,
        'labelWidth': labelWidth,
        'labelHeight': labelHeight,
        'density': density,
        'labelType': labelType,
        'copies': copies,
        'verifyBeforePrint': verifyBeforePrint,
        'loggingEnabled': loggingEnabled,
        'printerId': printerId,
        'printerName': printerName,
        'scanSource': scanSource.name,
        'printerKind': printerKind.name,
        'zebraShiftDots': zebraShiftDots,
      };

  /// Reads JSON and clamps every value into its allowed range.
  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    int i(String k, int def, int lo, int hi) {
      final v = j[k];
      return (v is num ? v.toInt() : def).clamp(lo, hi);
    }

    String? s(String k) => j[k] is String ? j[k] as String : null;
    bool b(String k, bool def) => j[k] is bool ? j[k] as bool : def;
    var width = i('labelWidth', d.labelWidth, 8, 400);
    width -= width % 8;
    final lists = j['listIds'];
    return AppSettings(
      eventSlug: s('eventSlug'),
      eventName: s('eventName'),
      listIds: lists is List ? lists.whereType<num>().map((n) => n.toInt()).toList() : const [],
      badgeTemplate: s('badgeTemplate') ?? d.badgeTemplate,
      fontSize: i('fontSize', d.fontSize, 8, 200),
      bold: b('bold', d.bold),
      labelWidth: width,
      labelHeight: i('labelHeight', d.labelHeight, 8, 2000),
      density: i('density', d.density, 1, 5),
      labelType: i('labelType', d.labelType, 1, 3),
      copies: i('copies', d.copies, 1, 99),
      verifyBeforePrint: b('verifyBeforePrint', d.verifyBeforePrint),
      loggingEnabled: b('loggingEnabled', d.loggingEnabled),
      printerId: s('printerId'),
      printerName: s('printerName'),
      scanSource: s('scanSource') == ScanSource.hardware.name ? ScanSource.hardware : ScanSource.camera,
      printerKind: s('printerKind') == PrinterKind.zebra.name ? PrinterKind.zebra : PrinterKind.b1,
      zebraShiftDots: i('zebraShiftDots', d.zebraShiftDots, -100, 100),
    );
  }
}

class SettingsStore {
  SettingsStore._(this._prefs, this._value);

  static const _key = 'settings_v1';
  final SharedPreferences _prefs;
  AppSettings _value;

  AppSettings get value => _value;

  static Future<SettingsStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    var v = const AppSettings();
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        final j = jsonDecode(raw);
        if (j is Map<String, dynamic>) v = AppSettings.fromJson(j);
      } on FormatException {
        // keep defaults
      }
    }
    return SettingsStore._(prefs, v);
  }

  Future<void> save(AppSettings s) async {
    _value = AppSettings.fromJson(s.toJson());
    await _prefs.setString(_key, jsonEncode(_value.toJson()));
  }
}
