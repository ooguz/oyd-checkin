import 'models.dart';

/// Everything the check-in flow needs from Pretix. Online-only today; an
/// offline implementation (local DB + sync queue) can slot in later.
abstract interface class PretixGateway {
  Future<List<PretixEvent>> events();
  Future<List<CheckinList>> checkinLists(String eventSlug);
  Future<RedeemOutcome> redeem({required String secret, required List<int> lists, required String nonce});
  Future<List<Attendee>> search({required String query, required List<int> lists});
}
