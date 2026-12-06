import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oyd_checkin/app/checkin_controller.dart';
import 'package:oyd_checkin/app/checkin_state.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/printer/b1_printer.dart';
import 'package:oyd_checkin/printer/printer_connection.dart';
import 'package:oyd_checkin/storage/print_log.dart';
import 'package:oyd_checkin/storage/settings.dart';

import 'fakes.dart';

void main() {
  late Directory dir;
  late FakeGateway gw;
  late FakeLabelPrinter printer;
  late PrintLog log;
  late AppSettings settings;
  late DateTime clock;
  var nonceN = 0;

  CheckinController make({bool withGateway = true}) => CheckinController(
        gateway: withGateway ? gw : null,
        printer: printer,
        log: log,
        settings: () => settings,
        deviceName: 'Kapı 1',
        now: () => clock,
        newNonce: () => 'nonce-${++nonceN}',
      );

  List<Map<String, dynamic>> logLines() => log.file.existsSync()
      ? log.file.readAsLinesSync().map((l) => jsonDecode(l) as Map<String, dynamic>).toList()
      : [];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('oydctl');
    gw = FakeGateway();
    printer = FakeLabelPrinter();
    log = PrintLog(dir);
    settings = const AppSettings(eventSlug: 'oyd2026', listIds: [44]);
    clock = DateTime(2026, 12, 6, 10);
    nonceN = 0;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('ok redeem prints badge and logs scan', () async {
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.onScan('secret-ada');
    expect(printer.printed, ['Ada Lovelace']);
    expect(c.state.result, isA<Printed>());
    expect((c.state.result as Printed).seq, 1);
    expect(gw.redeemCalls.single.lists, [44]);
    final l = logLines().single;
    expect(l['source'], 'pretix');
    expect(l['lookup'], 'scan');
    expect(l['pretix_event_slug'], 'oyd2026');
    expect(l['pretix_order_code'], 'ABC12');
    expect(l['pretix_position_id'], 23442);
    expect(l['device_name'], 'Kapı 1');
    expect(l['printer_name'], 'B1-TEST');
    expect(l['reprint'], false);
  });

  test('scanned URL is normalized to secret', () async {
    gw.queue.add(const RedeemOk(ada));
    await make().onScan('https://kayit.oyd.org.tr/t/?secret=secret-ada');
    expect(gw.redeemCalls.single.secret, 'secret-ada');
  });

  test('require_attention ok prints and flags result', () async {
    gw.queue.add(const RedeemOk(ada, requireAttention: true));
    final c = make();
    await c.onScan('x');
    expect((c.state.result as Printed).requireAttention, isTrue);
    expect(printer.printed, hasLength(1));
  });

  test('verifyBeforePrint shows NeedsVerification then prints edited text', () async {
    settings = settings.copyWith(verifyBeforePrint: true);
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.onScan('x');
    expect(c.state.result, isA<NeedsVerification>());
    expect((c.state.result as NeedsVerification).label, 'Ada Lovelace');
    expect(printer.printed, isEmpty);
    await c.confirmVerified('Ada K. Lovelace');
    expect(printer.printed, ['Ada K. Lovelace']);
    expect(c.state.result, isA<Printed>());
    expect(logLines().single['name'], 'Ada K. Lovelace');
  });

  test('cancel verification yields CheckedInNotPrinted, nothing printed', () async {
    settings = settings.copyWith(verifyBeforePrint: true);
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.onScan('x');
    c.cancelVerification();
    expect(c.state.result, isA<CheckedInNotPrinted>());
    expect(printer.printed, isEmpty);
    expect(logLines(), isEmpty);
  });

  test('already redeemed asks, confirm prints with reprint flag', () async {
    gw.queue.add(const RedeemAlreadyRedeemed(ada));
    final c = make();
    await c.onScan('x');
    expect(c.state.result, isA<AlreadyRedeemed>());
    expect(printer.printed, isEmpty);
    await c.confirmPrintAlreadyRedeemed();
    expect(printer.printed, ['Ada Lovelace']);
    expect(logLines().single['reprint'], true);
    expect(gw.redeemCalls, hasLength(1));
  });

  test('already redeemed without attendee is a rejection', () async {
    gw.queue.add(const RedeemAlreadyRedeemed(null));
    final c = make();
    await c.onScan('x');
    expect((c.state.result as Rejected).reason, 'already_redeemed');
  });

  test('rejection and incomplete map to results', () async {
    gw.queue.addAll([const RedeemRejected('canceled', 'İptal'), const RedeemIncomplete()]);
    final c = make();
    await c.onScan('a');
    expect((c.state.result as Rejected).reason, 'canceled');
    expect((c.state.result as Rejected).explanation, 'İptal');
    await c.onScan('b');
    expect(c.state.result, isA<Incomplete>());
    expect(printer.printed, isEmpty);
  });

  test('duplicate scan within 3s ignored, after 3s accepted', () async {
    gw.queue.addAll([const RedeemOk(ada), const RedeemAlreadyRedeemed(ada)]);
    final c = make();
    await c.onScan('x');
    clock = clock.add(const Duration(seconds: 2));
    await c.onScan('x');
    expect(gw.redeemCalls, hasLength(1));
    clock = clock.add(const Duration(seconds: 2));
    await c.onScan('x');
    expect(gw.redeemCalls, hasLength(2));
  });

  test('different secret is accepted immediately', () async {
    gw.queue.addAll([const RedeemOk(ada), const RedeemOk(ada)]);
    final c = make();
    await c.onScan('x');
    await c.onScan('y');
    expect(gw.redeemCalls, hasLength(2));
  });

  test('scan while busy ignored', () async {
    final pending = Completer<RedeemOutcome>();
    gw.queue.add(pending);
    final c = make();
    final first = c.onScan('x');
    expect(c.state.busy, isTrue);
    await c.onScan('y');
    expect(gw.redeemCalls, hasLength(1));
    pending.complete(const RedeemOk(ada));
    await first;
    expect(c.state.busy, isFalse);
  });

  test('printer not connected yields PrinterNotReady without network call', () async {
    printer.stateN.value = PrinterState.disconnected;
    final c = make();
    await c.onScan('x');
    expect(c.state.result, isA<PrinterNotReady>());
    expect(gw.redeemCalls, isEmpty);
  });

  test('scanning setup QR on main screen shows setupCode result', () async {
    final c = make();
    await c.onScan('{"handshake_version": 1, "url": "https://kayit.oyd.org.tr", "token": "abc"}');
    expect(c.state.result, isA<SetupCodeScanned>());
    expect(gw.redeemCalls, isEmpty);
  });

  test('print failure after ok redeem yields printFailed with checkedIn', () async {
    printer.failWith = PrinterTimeout('Print did not finish in time');
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.onScan('x');
    final r = c.state.result as PrintFailed;
    expect(r.checkedIn, isTrue);
    expect(r.label, 'Ada Lovelace');
    expect(logLines(), isEmpty);
    printer.failWith = null;
    await c.reprintLast();
    expect(printer.printed, ['Ada Lovelace']);
  });

  test('auth error yields deviceRevoked result', () async {
    gw.queue.add(const PretixAuthException(401));
    final c = make();
    await c.onScan('x');
    expect(c.state.result, isA<DeviceRevoked>());
  });

  test('http error yields rejection with status', () async {
    gw.queue.add(const PretixHttpException(502, 'Bad gateway'));
    final c = make();
    await c.onScan('x');
    expect((c.state.result as Rejected).reason, 'http_502');
  });

  test('retry reuses nonce and ignores taps while busy', () async {
    final pending = Completer<RedeemOutcome>();
    gw.queue.addAll([const PretixNetworkException('timeout'), pending]);
    final c = make();
    await c.onScan('x');
    expect(c.state.result, isA<NetworkError>());
    final r1 = c.retry();
    await c.retry();
    await c.retry();
    pending.complete(const RedeemOk(ada));
    await r1;
    expect(gw.redeemCalls, hasLength(2));
    expect(gw.redeemCalls[1].nonce, gw.redeemCalls[0].nonce);
    expect(c.state.result, isA<Printed>());
  });

  test('search redeem logs lookup search', () async {
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.redeemFromSearch(ada);
    expect(gw.redeemCalls.single.secret, 'secret-ada');
    expect(logLines().single['lookup'], 'search');
  });

  test('search uses configured lists', () async {
    gw.searchResult = [ada];
    final c = make();
    expect(await c.search('ada'), [ada]);
    expect(await make(withGateway: false).search('ada'), isEmpty);
  });

  test('manual print logs source manual and needs no gateway', () async {
    final c = make(withGateway: false);
    await c.printManual('  Şule Yılmaz  ');
    expect(printer.printed, ['Şule Yılmaz']);
    final l = logLines().single;
    expect(l['source'], 'manual');
    expect(l['lookup'], isNull);
    expect(l['pretix_event_slug'], isNull);
  });

  test('manual print with blank text does nothing', () async {
    final c = make(withGateway: false);
    await c.printManual('   ');
    expect(printer.printed, isEmpty);
  });

  test('reprintLast prints last label with reprint flag', () async {
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.onScan('x');
    await c.reprintLast();
    expect(printer.printed, ['Ada Lovelace', 'Ada Lovelace']);
    final lines = logLines();
    expect(lines[1]['reprint'], true);
    expect(lines[1]['source'], 'pretix');
    expect(lines[1]['seq'], 2);
    expect(c.state.lastLabel, 'Ada Lovelace');
  });

  test('scan ignored while already-redeemed decision is pending', () async {
    gw.queue.addAll([const RedeemAlreadyRedeemed(ada), const RedeemOk(ada)]);
    final c = make();
    await c.onScan('x');
    clock = clock.add(const Duration(seconds: 5));
    await c.onScan('x');
    await c.onScan('y');
    expect(gw.redeemCalls, hasLength(1));
    expect(c.state.result, isA<AlreadyRedeemed>());
  });

  test('scan ignored while verification is pending', () async {
    settings = settings.copyWith(verifyBeforePrint: true);
    gw.queue.addAll([const RedeemOk(ada), const RedeemOk(ada)]);
    final c = make();
    await c.onScan('x');
    clock = clock.add(const Duration(seconds: 5));
    await c.onScan('y');
    await c.redeemFromSearch(ada);
    expect(gw.redeemCalls, hasLength(1));
    await c.confirmVerified('Ada Lovelace');
    expect(printer.printed, ['Ada Lovelace']);
  });

  test('cancel verification then reprint prints the cancelled attendee', () async {
    const bob = Attendee(
        positionId: 2, orderCode: 'BOB1', name: 'Bob', company: '', item: '', secret: 'sb');
    gw.queue.addAll([const RedeemOk(ada), const RedeemOk(bob)]);
    final c = make();
    await c.onScan('a');
    settings = settings.copyWith(verifyBeforePrint: true);
    await c.onScan('b');
    c.cancelVerification();
    await c.reprintLast();
    expect(printer.printed, ['Ada Lovelace', 'Bob']);
    expect(logLines().last['pretix_order_code'], 'BOB1');
  });

  test('unexpected gateway error clears busy and shows an error', () async {
    gw.queue.add(TypeError());
    final c = make();
    await c.onScan('x');
    expect(c.state.busy, isFalse);
    expect(c.state.result, isA<Rejected>());
    gw.queue.add(const RedeemOk(ada));
    await c.onScan('y');
    expect(printer.printed, ['Ada Lovelace']);
  });

  test('printer Error after ok redeem yields PrintFailed and clears busy', () async {
    printer.failWith = ArgumentError('bad bitmap');
    gw.queue.add(const RedeemOk(ada));
    final c = make();
    await c.onScan('x');
    expect(c.state.busy, isFalse);
    expect((c.state.result as PrintFailed).checkedIn, isTrue);
  });

  test('log failure after a successful print still reports Printed', () async {
    final mem = MemoryPrintLog()..failSeq = const FileSystemException('disk full');
    final c = CheckinController(
        gateway: gw, printer: printer, log: mem, settings: () => settings, now: () => clock);
    gw.queue.add(const RedeemOk(ada));
    await c.onScan('x');
    expect(c.state.busy, isFalse);
    expect(c.state.result, isA<Printed>());
    expect(printer.printed, ['Ada Lovelace']);
  });

  test('logging disabled still prints', () async {
    settings = settings.copyWith(loggingEnabled: false);
    gw.queue.add(const RedeemOk(ada));
    await make().onScan('x');
    expect(printer.printed, hasLength(1));
    expect(logLines(), isEmpty);
  });
}
