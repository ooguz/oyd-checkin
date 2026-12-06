/// A ticket holder as the app needs it (built from a Pretix order position).
class Attendee {
  const Attendee({
    required this.positionId,
    required this.orderCode,
    required this.name,
    required this.company,
    required this.item,
    required this.secret,
    this.lastCheckin,
  });

  final int positionId;
  final String? orderCode;
  final String name;
  final String company;
  final String item;
  final String secret;
  final DateTime? lastCheckin;
}

/// Contents of the Pretix device setup QR code.
class SetupHandshake {
  const SetupHandshake({required this.url, required this.token});
  final String url;
  final String token;
}

/// Result of Pretix device initialization; stored in secure storage.
class DeviceCredentials {
  const DeviceCredentials({
    required this.baseUrl,
    required this.organizer,
    required this.apiToken,
    required this.deviceId,
    required this.deviceName,
  });

  final String baseUrl;
  final String organizer;
  final String apiToken;
  final int deviceId;
  final String deviceName;

  Map<String, dynamic> toJson() => {
        'base_url': baseUrl,
        'organizer': organizer,
        'api_token': apiToken,
        'device_id': deviceId,
        'device_name': deviceName,
      };

  factory DeviceCredentials.fromJson(Map<String, dynamic> j) => DeviceCredentials(
        baseUrl: j['base_url'] as String,
        organizer: j['organizer'] as String,
        apiToken: j['api_token'] as String,
        deviceId: (j['device_id'] as num).toInt(),
        deviceName: (j['device_name'] as String?) ?? '',
      );
}

class PretixEvent {
  const PretixEvent({required this.slug, required this.name});
  final String slug;
  final String name;
}

class CheckinList {
  const CheckinList({required this.id, required this.name});
  final int id;
  final String name;
}

sealed class RedeemOutcome {
  const RedeemOutcome();
}

class RedeemOk extends RedeemOutcome {
  const RedeemOk(this.attendee, {this.requireAttention = false});
  final Attendee attendee;
  final bool requireAttention;
}

class RedeemAlreadyRedeemed extends RedeemOutcome {
  const RedeemAlreadyRedeemed(this.attendee);
  final Attendee? attendee;
}

class RedeemRejected extends RedeemOutcome {
  const RedeemRejected(this.reason, this.explanation);
  final String reason;
  final String? explanation;
}

class RedeemIncomplete extends RedeemOutcome {
  const RedeemIncomplete();
}

/// 401/403 without a check-in status body: the device was revoked or lacks rights.
class PretixAuthException implements Exception {
  const PretixAuthException(this.status);
  final int status;
  @override
  String toString() => 'PretixAuthException(HTTP $status)';
}

/// No connection, DNS failure, TLS error or timeout.
class PretixNetworkException implements Exception {
  const PretixNetworkException(this.cause);
  final String cause;
  @override
  String toString() => 'PretixNetworkException($cause)';
}

/// Unexpected HTTP status. [bodySnippet] is at most 200 characters.
class PretixHttpException implements Exception {
  const PretixHttpException(this.status, this.bodySnippet);
  final int status;
  final String bodySnippet;
  @override
  String toString() => 'PretixHttpException(HTTP $status: $bodySnippet)';
}

/// The device's security profile does not allow check-in search.
class PretixSearchForbidden implements Exception {
  const PretixSearchForbidden();
}
