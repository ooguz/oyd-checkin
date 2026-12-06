import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:oyd_checkin/pretix/gateway.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
import 'package:oyd_checkin/storage/print_log.dart';
import 'package:oyd_checkin/storage/settings.dart';

const ada = Attendee(
  positionId: 23442,
  orderCode: 'ABC12',
  name: 'Ada Lovelace',
  company: 'OYD',
  item: 'Konferans',
  secret: 'secret-ada',
);

/// Programmable gateway: each redeem takes the next queued answer, which may
/// be a [RedeemOutcome], an [Exception] to throw, or a [Completer] to await.
class FakeGateway implements PretixGateway {
  final queue = <Object>[];
  final redeemCalls = <({String secret, List<int> lists, String nonce})>[];
  List<Attendee> searchResult = const [];
  Object? searchError;
  final searchQueries = <String>[];

  @override
  Future<RedeemOutcome> redeem(
      {required String secret, required List<int> lists, required String nonce}) async {
    redeemCalls.add((secret: secret, lists: lists, nonce: nonce));
    final next = queue.removeAt(0);
    if (next is Completer<RedeemOutcome>) return next.future;
    if (next is Exception) throw next;
    if (next is Error) throw next;
    return next as RedeemOutcome;
  }

  @override
  Future<List<Attendee>> search({required String query, required List<int> lists}) async {
    searchQueries.add(query);
    if (searchError != null) throw searchError!;
    return searchResult;
  }

  @override
  Future<List<CheckinList>> checkinLists(String eventSlug) async => const [];

  @override
  Future<List<PretixEvent>> events() async => const [];
}

class FakeLabelPrinter implements LabelPrinter {
  final stateN = ValueNotifier(PrinterState.connected);
  final printed = <String>[];
  Object? failWith;

  @override
  ValueListenable<PrinterState> get state => stateN;

  @override
  String? get printerName => 'B1-TEST';

  @override
  Future<void> printText(String text, AppSettings s) async {
    if (stateN.value != PrinterState.connected) throw PrinterDisconnected();
    if (failWith != null) throw failWith!;
    printed.add(text);
  }
}

/// In-memory log for widget tests (real file IO hangs inside fake async).
class MemoryPrintLog extends PrintLog {
  MemoryPrintLog() : super(Directory('/nonexistent'));
  final entries = <PrintLogEntry>[];
  int _seq = 0;

  Object? failSeq;

  @override
  Future<int> nextSeq() async {
    if (failSeq != null) throw failSeq!;
    return ++_seq;
  }

  @override
  Future<void> append(PrintLogEntry e, {required bool enabled, DateTime? now}) async {
    if (enabled) entries.add(e);
  }

  @override
  Future<void> clear() async => entries.clear();
}
