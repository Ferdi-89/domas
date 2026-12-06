import 'guest_bill.dart';

/// Kontrak repository publik read-only untuk halaman Guest Webview (`UC-23`).
abstract class GuestBillRepository {
  Future<GuestSplitBill?> fetchGuestBill(String guestToken);
}
