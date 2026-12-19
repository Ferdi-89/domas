import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/features/split_bills/domain/guest_bill.dart';
import 'package:inisiator/features/split_bills/domain/split_bill.dart';

void main() {
  group('GuestSplitBill & Privacy Guard', () {
    test('validates UUID token format cleanly', () {
      expect(
        GuestSplitBill.isValidUuid('11111111-1111-4000-8000-000000000001'),
        isTrue,
      );
      expect(GuestSplitBill.isValidUuid('token-tamu-001'), isFalse);
      expect(GuestSplitBill.isValidUuid(''), isFalse);
    });

    test('parses RPC payload cleanly without exposing sensitive fields', () {
      final rawRpc = <String, dynamic>{
        'id': '00000000-0000-4000-8000-000000000001',
        'user_id': 'secret-owner-uuid',
        'title': 'Makan Malam Bareng',
        'organizer_name': 'Raka Pratama',
        'total_amount': 110000,
        'tax_amount': 10000,
        'discount_amount': 0,
        'status': 'active',
        'payment_info': 'Bank BCA 8210-4491-22 a.n. Raka Pratama',
        'members': [
          {
            'id': 1,
            'name': 'Budi Santoso',
            'phone_number': '6281244910021',
            'amount_owed': 55000,
            'is_paid': false,
          },
          {
            'id': 2,
            'name': 'Raka Pratama',
            'amount_owed': 55000,
            'is_paid': true,
          },
        ],
        'items': [
          {'id': 10, 'name': 'Sate Ayam', 'price': 50000, 'quantity': 2},
        ],
      };

      final guestBill = GuestSplitBill.fromRpcMap(rawRpc);

      expect(guestBill.title, 'Makan Malam Bareng');
      expect(guestBill.organizerName, 'Raka Pratama');
      expect(guestBill.totalAmount, 110000);
      expect(guestBill.itemsSubtotal, 100000);
      expect(guestBill.status, SplitBillStatus.active);
      expect(guestBill.members.length, 2);
      expect(guestBill.members.first.name, 'Budi Santoso');
      expect(guestBill.members.first.amountOwed, 55000);
      expect(guestBill.copyablePaymentTarget, '8210449122');
      expect(guestBill.shortRef, '#INS-000001');
    });
  });
}
