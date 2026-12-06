import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_providers.dart';
import '../data/supabase_guest_bill_repository.dart';
import '../domain/guest_bill.dart';
import '../domain/guest_bill_repository.dart';

final guestBillRepositoryProvider = Provider<GuestBillRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const UnconfiguredGuestBillRepository();
  return SupabaseGuestBillRepository(client);
});

/// Provider publik read-only untuk memuat struk tamu berdasarkan `guest_token`
/// tanpa membutuhkan sesi login.
final guestBillProvider =
    FutureProvider.autoDispose.family<GuestSplitBill?, String>((ref, token) {
  return ref.watch(guestBillRepositoryProvider).fetchGuestBill(token);
});
