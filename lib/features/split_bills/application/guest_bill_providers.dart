import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/firebase_providers.dart';
import '../data/firestore_guest_bill_repository.dart';
import '../domain/guest_bill.dart';
import '../domain/guest_bill_repository.dart';

final guestBillRepositoryProvider = Provider<GuestBillRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  if (firestore == null) return const UnconfiguredGuestBillRepository();
  return FirestoreGuestBillRepository(firestore);
});

/// Provider publik read-only untuk memuat struk tamu berdasarkan `guest_token`
/// tanpa membutuhkan sesi login.
final guestBillProvider = FutureProvider.autoDispose
    .family<GuestSplitBill?, String>((ref, token) {
      return ref.watch(guestBillRepositoryProvider).fetchGuestBill(token);
    });
