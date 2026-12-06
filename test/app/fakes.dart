import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:oyd_checkin/pretix/gateway.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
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

  @override
  Future<RedeemOutcome> redeem(
      {required String secret, required List<int> lists, required String nonce}) async {
    redeemCalls.add((secret: secret, lists: lists, nonce: nonce));
    final next = queue.removeAt(0);
    if (next is Completer<RedeemOutcome>) return next.future;
    if (next is Exception) throw next;
    return next as RedeemOutcome;
  }

  @override
  Future<List<Attendee>> search({required String query, required List<int> lists}) async {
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
  Exception? failWith;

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
