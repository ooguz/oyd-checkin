import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oyd_checkin/pretix/models.dart';
import 'package:oyd_checkin/pretix/online_gateway.dart';

String fx(String name) => File('test/pretix/fixtures/$name').readAsStringSync();

http.Response json(String name, [int status = 200]) => http.Response.bytes(
    utf8.encode(fx(name)), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

const creds = DeviceCredentials(
  baseUrl: 'https://kayit.example.org',
  organizer: 'oyd',
  apiToken: 'tok123',
  deviceId: 5,
  deviceName: 'Kapı 1',
);

/// Routes by path; records requests.
MockClient router(Map<String, http.Response Function(http.Request)> routes, List<http.Request> log) =>
    MockClient((req) async {
      log.add(req);
      final key = '${req.method} ${req.url.path}';
      final h = routes[key];
      if (h == null) return http.Response('{"detail":"Not found."}', 404);
      return h(req);
    });

const itemsPath = 'GET /api/v1/organizers/oyd/events/oyd2026/items/';
const redeemPath = 'POST /api/v1/organizers/oyd/checkinrpc/redeem/';

OnlinePretixGateway gw(MockClient c, {Duration timeout = const Duration(seconds: 10)}) =>
    OnlinePretixGateway(client: c, creds: creds, eventSlug: 'oyd2026', locale: 'tr', timeout: timeout);

void main() {
  test('initialize posts token and returns credentials', () async {
    final log = <http.Request>[];
    final c = router({'POST /api/v1/device/initialize': (_) => json('initialize.json')}, log);
    final got = await PretixDeviceSetup(c).initialize(
      const SetupHandshake(url: 'https://kayit.example.org', token: 'inittok'),
      const DeviceIdentity(
          hardwareBrand: 'Google', hardwareModel: 'Pixel 8', osName: 'Android', osVersion: '15',
          softwareVersion: '1.0.0'),
    );
    final body = jsonDecode(log.single.body) as Map<String, dynamic>;
    expect(body['token'], 'inittok');
    expect(body['software_brand'], 'OYD Check-in');
    expect(body['hardware_model'], 'Pixel 8');
    expect(got.apiToken, 'devtok123');
    expect(got.organizer, 'oyd');
    expect(got.deviceId, 5);
    expect(got.deviceName, 'Kapı 1');
    expect(got.baseUrl, 'https://kayit.example.org');
  });

  test('credentials json round-trip', () {
    final back = DeviceCredentials.fromJson(creds.toJson());
    expect(back.apiToken, 'tok123');
    expect(back.deviceName, 'Kapı 1');
  });

  test('revoke posts with device auth', () async {
    final log = <http.Request>[];
    final c = router({'POST /api/v1/device/revoke': (_) => http.Response('', 200)}, log);
    await PretixDeviceSetup(c).revoke(creds);
    expect(log.single.headers['Authorization'], 'Device tok123');
  });

  test('requests carry Device auth header', () async {
    final log = <http.Request>[];
    final c = router({
      'GET /api/v1/organizers/oyd/events/oyd2026/checkinlists/': (_) => json('checkinlists.json'),
    }, log);
    await gw(c).checkinLists('oyd2026');
    expect(log.single.headers['Authorization'], 'Device tok123');
  });

  test('checkin lists parsed', () async {
    final c = router({
      'GET /api/v1/organizers/oyd/events/oyd2026/checkinlists/': (_) => json('checkinlists.json'),
    }, []);
    final l = await gw(c).checkinLists('oyd2026');
    expect(l.map((x) => x.id), [44, 45]);
    expect(l.first.name, 'Giriş');
  });

  test('redeem ok maps attendee with item name', () async {
    final log = <http.Request>[];
    final c = router({redeemPath: (_) => json('redeem_ok.json', 201), itemsPath: (_) => json('items.json')}, log);
    final r = await gw(c).redeem(secret: 'z3f', lists: [44, 45], nonce: 'n-1');
    expect(r, isA<RedeemOk>());
    final ok = r as RedeemOk;
    expect(ok.requireAttention, isFalse);
    expect(ok.attendee.name, 'Ada Lovelace');
    expect(ok.attendee.company, 'OYD');
    expect(ok.attendee.orderCode, 'ABC12');
    expect(ok.attendee.item, 'Konferans');
    expect(ok.attendee.positionId, 23442);
    final body = jsonDecode(log.firstWhere((q) => q.method == 'POST').body) as Map<String, dynamic>;
    expect(body, {
      'secret': 'z3f',
      'source_type': 'barcode',
      'type': 'entry',
      'lists': [44, 45],
      'nonce': 'n-1',
      'questions_supported': false,
    });
  });

  test('redeem ok with require_attention', () async {
    final c = router({redeemPath: (_) => json('redeem_ok_attention.json', 201), itemsPath: (_) => json('items.json')}, []);
    final r = await gw(c).redeem(secret: 'z', lists: [44], nonce: 'n');
    expect((r as RedeemOk).requireAttention, isTrue);
  });

  test('already_redeemed keeps attendee and last checkin', () async {
    final c = router({redeemPath: (_) => json('redeem_already.json', 400), itemsPath: (_) => json('items.json')}, []);
    final r = await gw(c).redeem(secret: 'z', lists: [44], nonce: 'n');
    expect(r, isA<RedeemAlreadyRedeemed>());
    final a = (r as RedeemAlreadyRedeemed).attendee!;
    expect(a.name, 'Ada Lovelace');
    expect(a.lastCheckin, DateTime.utc(2026, 12, 6, 11, 30));
  });

  test('404 with status body maps to RedeemRejected(invalid)', () async {
    final c = router({redeemPath: (_) => json('redeem_invalid.json', 404), itemsPath: (_) => json('items.json')}, []);
    final r = await gw(c).redeem(secret: 'z', lists: [44], nonce: 'n');
    expect(r, isA<RedeemRejected>());
    expect((r as RedeemRejected).reason, 'invalid');
  });

  test('rejection keeps reason_explanation', () async {
    final c = router({redeemPath: (_) => json('redeem_rules.json', 400), itemsPath: (_) => json('items.json')}, []);
    final r = await gw(c).redeem(secret: 'z', lists: [44], nonce: 'n') as RedeemRejected;
    expect(r.reason, 'rules');
    expect(r.explanation, 'Yalnızca öğleden sonra');
  });

  test('incomplete maps to RedeemIncomplete', () async {
    final c = router({redeemPath: (_) => json('redeem_incomplete.json', 400), itemsPath: (_) => json('items.json')}, []);
    expect(await gw(c).redeem(secret: 'z', lists: [44], nonce: 'n'), isA<RedeemIncomplete>());
  });

  test('items fetched once and failure leaves item empty', () async {
    final log = <http.Request>[];
    final c = router({redeemPath: (_) => json('redeem_ok.json', 201)}, log); // items → 404
    final g = gw(c);
    final r1 = await g.redeem(secret: 'z', lists: [44], nonce: 'n1') as RedeemOk;
    await g.redeem(secret: 'z', lists: [44], nonce: 'n2');
    expect(r1.attendee.item, '');
    expect(log.where((q) => q.url.path.endsWith('/items/')), hasLength(1));
  });

  test('401 maps to PretixAuthException', () async {
    final c = router({redeemPath: (_) => http.Response('{"detail":"Invalid token."}', 401)}, []);
    expect(gw(c).redeem(secret: 'z', lists: [44], nonce: 'n'), throwsA(isA<PretixAuthException>()));
  });

  test('timeout maps to PretixNetworkException', () async {
    final c = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return http.Response('{}', 200);
    });
    expect(gw(c, timeout: const Duration(milliseconds: 20)).checkinLists('oyd2026'),
        throwsA(isA<PretixNetworkException>()));
  });

  test('socket error maps to PretixNetworkException', () async {
    final c = MockClient((_) async => throw const SocketException('no route'));
    expect(gw(c).checkinLists('oyd2026'), throwsA(isA<PretixNetworkException>()));
  });

  test('events follows pagination and picks locale name', () async {
    final c = MockClient((req) async {
      if (req.url.queryParameters['page'] == '2') return json('events_page2.json');
      return json('events_page1.json');
    });
    final ev = await gw(c).events();
    expect(ev.map((e) => e.slug), ['oyd2026', 'only-en', 'only-de']);
    expect(ev.map((e) => e.name), ['OYD 2026', 'Only English', 'Nur Deutsch']);
  });

  test('search passes lists and maps results', () async {
    final log = <http.Request>[];
    final c = router({
      'GET /api/v1/organizers/oyd/checkinrpc/search/': (_) => json('search.json'),
      itemsPath: (_) => json('items.json'),
    }, log);
    final r = await gw(c).search(query: 'ada', lists: [44, 45]);
    expect(r.map((a) => a.name), ['Ada Lovelace', 'Grace Hopper']);
    expect(r[1].lastCheckin, isNotNull);
    final q = log.firstWhere((x) => x.url.path.endsWith('/search/')).url;
    expect(q.queryParameters['search'], 'ada');
    expect(q.queryParametersAll['list'], ['44', '45']);
  });

  test('search 403 maps to PretixSearchForbidden', () async {
    final c = router({
      'GET /api/v1/organizers/oyd/checkinrpc/search/': (_) =>
          http.Response('{"detail":"You do not have permission."}', 403),
    }, []);
    expect(gw(c).search(query: 'ada', lists: [44]), throwsA(isA<PretixSearchForbidden>()));
  });

  test('token never appears in exception messages', () async {
    final c = router({redeemPath: (r) => http.Response('Server error for ${r.headers['Authorization']}', 500)}, []);
    try {
      await gw(c).redeem(secret: 'z', lists: [44], nonce: 'n');
      fail('should throw');
    } on PretixHttpException catch (e) {
      expect(e.status, 500);
      expect(e.toString(), isNot(contains('tok123')));
    }
  });
}
