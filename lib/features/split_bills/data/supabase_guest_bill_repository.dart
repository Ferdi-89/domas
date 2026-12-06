import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../domain/guest_bill.dart';
import '../domain/guest_bill_repository.dart';

/// Implementasi [GuestBillRepository] yang memanggil RPC read-only
/// `get_guest_split_bill(p_guest_token)` dengan akses publik `anon`.
class SupabaseGuestBillRepository implements GuestBillRepository {
  SupabaseGuestBillRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<GuestSplitBill?> fetchGuestBill(String guestToken) async {
    final normalized = guestToken.trim();
    if (!GuestSplitBill.isValidUuid(normalized)) {
      return null;
    }

    try {
      final response = await _client.rpc(
        'get_guest_split_bill',
        params: <String, dynamic>{'p_guest_token': normalized},
      );

      if (response == null) return null;
      if (response is Map) {
        return GuestSplitBill.fromRpcMap(Map<String, dynamic>.from(response));
      }
      if (response is List && response.isNotEmpty && response.first is Map) {
        return GuestSplitBill.fromRpcMap(
          Map<String, dynamic>.from(response.first as Map),
        );
      }
      return null;
    } catch (error) {
      throw FailureMapper.fromException(error);
    }
  }
}

class UnconfiguredGuestBillRepository implements GuestBillRepository {
  const UnconfiguredGuestBillRepository();

  @override
  Future<GuestSplitBill?> fetchGuestBill(String guestToken) async => null;
}
