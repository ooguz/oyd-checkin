import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'gateway.dart';
import 'models.dart';

class DeviceIdentity {
  const DeviceIdentity({
    required this.hardwareBrand,
    required this.hardwareModel,
    required this.osName,
    required this.osVersion,
    required this.softwareVersion,
  });

  final String hardwareBrand;
  final String hardwareModel;
  final String osName;
  final String osVersion;
  final String softwareVersion;
}

const softwareBrand = 'OYD Check-in';
const _defaultTimeout = Duration(seconds: 10);

class _Resp {
  _Resp(this.status, this.body, this.json);
  final int status;
  final String body;
  final Object? json;
}

/// First 200 characters of a response body, with [secret] masked out.
String _snippet(String s, [String? secret]) {
  var t = s;
  if (secret != null && secret.isNotEmpty) t = t.replaceAll(secret, '***');
  return t.length > 200 ? t.substring(0, 200) : t;
}

Future<_Resp> _send(http.Client c, String method, Uri url,
    {String? token, Object? body, Duration timeout = _defaultTimeout}) async {
  final req = http.Request(method, url)
    ..headers['Accept'] = 'application/json';
  if (token != null) req.headers['Authorization'] = 'Device $token';
  if (body != null) {
    req.headers['Content-Type'] = 'application/json';
    req.body = jsonEncode(body);
  }
  try {
    final streamed = await c.send(req).timeout(timeout);
    final res = await http.Response.fromStream(streamed).timeout(timeout);
    final text = utf8.decode(res.bodyBytes, allowMalformed: true);
    Object? j;
    try {
      j = text.trim().isEmpty ? null : jsonDecode(text);
    } on FormatException {
      j = null;
    }
    return _Resp(res.statusCode, text, j);
  } on TimeoutException {
    throw const PretixNetworkException('timeout');
  } on SocketException catch (e) {
    throw PretixNetworkException(e.message);
  } on HandshakeException catch (e) {
    throw PretixNetworkException('TLS: ${e.message}');
  } on http.ClientException catch (e) {
    throw PretixNetworkException(e.message);
  }
}

/// Device provisioning: `device/initialize` and `device/revoke`.
class PretixDeviceSetup {
  PretixDeviceSetup(this._client, {this.timeout = _defaultTimeout});
  final http.Client _client;
  final Duration timeout;

  Future<DeviceCredentials> initialize(SetupHandshake h, DeviceIdentity id) async {
    final r = await _send(_client, 'POST', Uri.parse('${h.url}/api/v1/device/initialize'),
        timeout: timeout,
        body: {
          'token': h.token,
          'hardware_brand': id.hardwareBrand,
          'hardware_model': id.hardwareModel,
          'os_name': id.osName,
          'os_version': id.osVersion,
          'software_brand': softwareBrand,
          'software_version': id.softwareVersion,
          'info': <String, dynamic>{},
        });
    final j = r.json;
    if (r.status >= 300 || j is! Map<String, dynamic> || j['api_token'] is! String) {
      throw PretixHttpException(r.status, _snippet(r.body, h.token));
    }
    return DeviceCredentials(
      baseUrl: h.url,
      organizer: j['organizer'] as String,
      apiToken: j['api_token'] as String,
      deviceId: (j['device_id'] as num).toInt(),
      deviceName: (j['name'] as String?) ?? '',
    );
  }

  Future<void> revoke(DeviceCredentials c) async {
    final r = await _send(_client, 'POST', Uri.parse('${c.baseUrl}/api/v1/device/revoke'),
        token: c.apiToken, timeout: timeout);
    if (r.status >= 300) throw PretixHttpException(r.status, _snippet(r.body, c.apiToken));
  }
}

class OnlinePretixGateway implements PretixGateway {
  OnlinePretixGateway({
    required this.client,
    required this.creds,
    required this.eventSlug,
    required this.locale,
    this.timeout = _defaultTimeout,
  });

  final http.Client client;
  final DeviceCredentials creds;
  final String eventSlug;
  final String locale;
  final Duration timeout;
  Future<Map<int, String>>? _items;

  String get _org => Uri.encodeComponent(creds.organizer);
  Uri _u(String path, [Map<String, dynamic>? q]) {
    final base = Uri.parse('${creds.baseUrl}/api/v1/organizers/$_org/$path');
    return q == null ? base : base.replace(queryParameters: q);
  }

  Future<_Resp> _call(String method, Uri url, {Object? body}) =>
      _send(client, method, url, token: creds.apiToken, body: body, timeout: timeout);

  Never _fail(_Resp r) {
    if (r.status == 401 || r.status == 403) throw PretixAuthException(r.status);
    throw PretixHttpException(r.status, _snippet(r.body, creds.apiToken));
  }

  String _i18n(Object? v) {
    if (v is String) return v;
    if (v is Map) {
      for (final k in [locale, 'en']) {
        final s = v[k];
        if (s is String && s.isNotEmpty) return s;
      }
      for (final s in v.values) {
        if (s is String && s.isNotEmpty) return s;
      }
    }
    return '';
  }

  Future<List<Map<String, dynamic>>> _paged(Uri first) async {
    final out = <Map<String, dynamic>>[];
    Uri? next = first;
    var guard = 0;
    while (next != null && guard++ < 50) {
      final r = await _call('GET', next);
      final j = r.json;
      if (r.status >= 300 || j is! Map<String, dynamic>) _fail(r);
      out.addAll((j['results'] as List? ?? const []).whereType<Map<String, dynamic>>());
      final n = j['next'];
      next = n is String ? Uri.parse(n) : null;
    }
    return out;
  }

  @override
  Future<List<PretixEvent>> events() async => [
        for (final e in await _paged(_u('events/')))
          PretixEvent(slug: e['slug'] as String, name: _i18n(e['name'])),
      ];

  @override
  Future<List<CheckinList>> checkinLists(String eventSlug) async => [
        for (final l in await _paged(_u('events/${Uri.encodeComponent(eventSlug)}/checkinlists/')))
          CheckinList(id: (l['id'] as num).toInt(), name: _i18n(l['name'])),
      ];

  /// Product id → name for [eventSlug]; fetched once, empty on failure.
  Future<Map<int, String>> _itemNames() => _items ??= () async {
        try {
          final items = await _paged(_u('events/${Uri.encodeComponent(eventSlug)}/items/'));
          return {for (final i in items) (i['id'] as num).toInt(): _i18n(i['name'])};
        } on Exception {
          return <int, String>{};
        }
      }();

  static String? _orderCode(Object? o) {
    if (o is! String || o.trim().isEmpty) return null;
    final s = o.trim();
    if (s.contains('/orders/')) {
      final tail = s.split('/orders/').last.replaceAll(RegExp(r'/+$'), '');
      final code = tail.split('/').first;
      return code.isEmpty ? null : code;
    }
    return s;
  }

  Future<Attendee> _attendee(Map<String, dynamic> p) async {
    final names = await _itemNames();
    final item = p['item'];
    String itemName = '';
    if (item is num) itemName = names[item.toInt()] ?? '';
    if (item is Map) itemName = _i18n(item['name']);
    DateTime? last;
    final checkins = p['checkins'];
    if (checkins is List && checkins.isNotEmpty) {
      final dt = (checkins.last as Map)['datetime'];
      if (dt is String) last = DateTime.tryParse(dt);
    }
    final company = p['company'] ?? p['attendee_company'];
    return Attendee(
      positionId: (p['id'] as num?)?.toInt() ?? 0,
      orderCode: _orderCode(p['order']),
      name: ((p['attendee_name'] as String?) ?? '').trim(),
      company: company is String ? company.trim() : '',
      item: itemName,
      secret: (p['secret'] as String?) ?? '',
      lastCheckin: last,
    );
  }

  @override
  Future<RedeemOutcome> redeem(
      {required String secret, required List<int> lists, required String nonce}) async {
    final r = await _call('POST', _u('checkinrpc/redeem/'), body: {
      'secret': secret,
      'source_type': 'barcode',
      'type': 'entry',
      'lists': lists,
      'nonce': nonce,
      'questions_supported': false,
    });
    final j = r.json;
    if (j is! Map<String, dynamic> || j['status'] is! String) _fail(r);
    final pos = j['position'];
    final attendee = pos is Map<String, dynamic> ? await _attendee(pos) : null;
    switch (j['status']) {
      case 'ok':
        if (attendee == null) _fail(r);
        return RedeemOk(attendee, requireAttention: j['require_attention'] == true);
      case 'incomplete':
        return const RedeemIncomplete();
      default:
        final reason = (j['reason'] as String?) ?? 'unknown';
        if (reason == 'already_redeemed') return RedeemAlreadyRedeemed(attendee);
        final ex = (j['reason_explanation'] as String?)?.trim();
        return RedeemRejected(reason, ex == null || ex.isEmpty ? null : ex);
    }
  }

  @override
  Future<List<Attendee>> search({required String query, required List<int> lists}) async {
    final r = await _call('GET', _u('checkinrpc/search/', {
      'search': query,
      'list': [for (final l in lists) '$l'],
    }));
    if (r.status == 403) throw const PretixSearchForbidden();
    final j = r.json;
    if (r.status >= 300 || j is! Map<String, dynamic>) _fail(r);
    return [
      for (final p in (j['results'] as List? ?? const []).whereType<Map<String, dynamic>>())
        await _attendee(p),
    ];
  }
}
