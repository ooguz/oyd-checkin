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
