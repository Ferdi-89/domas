import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/features/split_bills/domain/bill_calculation_service.dart';

void main() {
  group('BillCalculationService (100% Reconciliation)', () {
    test('allocates odd division remainder to bill owner accurately', () {
      final result = BillCalculationService.calculate(
        members: const [
          CalculationMemberInput(key: 'owner', name: 'Raka', isOwner: true),
          CalculationMemberInput(key: 'budi', name: 'Budi'),
          CalculationMemberInput(key: 'siti', name: 'Siti'),
        ],
        items: const [
          CalculationItemInput(
            key: 'ayam',
            name: 'Ayam Bakar 1 Ekor',
            unitPrice: 100000,
          ),
        ],
      );

      expect(result.totalAmount, 100000);
      expect(result.memberShares['budi']!.amountOwed, 33333);
      expect(result.memberShares['siti']!.amountOwed, 33333);
      expect(result.memberShares['owner']!.amountOwed, 33334);

      final sum = result.memberShares.values.fold<double>(
        0,
        (acc, share) => acc + share.amountOwed,
      );
      expect(sum, result.totalAmount);
    });

    test('distributes tax and discount proportionally across itemized shares',
        () {
      // Budi = 40.000, Siti = 60.000 => subtotal 100.000
      // Tax = +10.000 (10%), Discount = -20.000 => Total = 90.000
      // Budi proportion = 40% => 40.000 + 4.000 - 8.000 = 36.000
      // Siti proportion = 60% => 60.000 + 6.000 - 12.000 = 54.000
      final result = BillCalculationService.calculate(
        members: const [
          CalculationMemberInput(key: 'budi', name: 'Budi', isOwner: true),
          CalculationMemberInput(key: 'siti', name: 'Siti'),
        ],
        items: const [
          CalculationItemInput(
            key: 'nasi',
            name: 'Nasi Goreng',
            unitPrice: 40000,
            memberWeights: {'budi': 1},
          ),
          CalculationItemInput(
            key: 'steak',
            name: 'Steak',
            unitPrice: 30000,
            quantity: 2,
            memberWeights: {'siti': 1},
          ),
        ],
        taxAmount: 10000,
        discountAmount: 20000,
      );

      expect(result.itemsSubtotal, 100000);
      expect(result.totalAmount, 90000);
      expect(result.memberShares['budi']!.amountOwed, 36000);
      expect(result.memberShares['siti']!.amountOwed, 54000);

      final sum = result.memberShares.values.fold<double>(
        0,
        (acc, s) => acc + s.amountOwed,
      );
      expect(sum, result.totalAmount);
    });

    test('supports multi-person uneven sharing and zero tax/discount', () {
      // Total 90.000 shared 2:1 between Raka and Andi + odd 7.000 tax
      final result = BillCalculationService.calculate(
        members: const [
          CalculationMemberInput(key: 'raka', name: 'Raka', isOwner: true),
          CalculationMemberInput(key: 'andi', name: 'Andi'),
          CalculationMemberInput(key: 'budi', name: 'Budi'),
        ],
        items: const [
          CalculationItemInput(
            key: 'pizza',
            name: 'Pizza',
            unitPrice: 90000,
            memberWeights: {'raka': 2, 'andi': 1},
          ),
          CalculationItemInput(
            key: 'tea',
            name: 'Teh',
            unitPrice: 15000,
            memberWeights: {'budi': 1},
          ),
        ],
      );

      expect(result.itemsSubtotal, 105000);
      expect(result.totalAmount, 105000);
      expect(result.memberShares['raka']!.amountOwed, 60000);
      expect(result.memberShares['andi']!.amountOwed, 30000);
      expect(result.memberShares['budi']!.amountOwed, 15000);
    });

    test('handles large discount cleanly without negative member balances', () {
      final result = BillCalculationService.calculate(
        members: const [
          CalculationMemberInput(key: 'owner', name: 'Raka', isOwner: true),
          CalculationMemberInput(key: 'budi', name: 'Budi'),
          CalculationMemberInput(key: 'siti', name: 'Siti'),
        ],
        items: const [
          CalculationItemInput(
            key: 'item1',
            name: 'Snack',
            unitPrice: 10000,
            memberWeights: {'budi': 1},
          ),
          CalculationItemInput(
            key: 'item2',
            name: 'Kopi',
            unitPrice: 20000,
            memberWeights: {'owner': 1, 'siti': 1},
          ),
        ],
        taxAmount: 3333,
        discountAmount: 25000,
      );

      expect(result.totalAmount, 8333);
      for (final share in result.memberShares.values) {
        expect(share.amountOwed, greaterThanOrEqualTo(0));
      }
      final sum = result.memberShares.values.fold<double>(
        0,
        (acc, s) => acc + s.amountOwed,
      );
      expect(sum, result.totalAmount);
    });
  });

  group('WhatsAppBillingHelper', () {
    test('normalizes Indonesian phone formats into 62xxx', () {
      expect(
        WhatsAppBillingHelper.normalizeIndonesianPhone('0812-4491-0021'),
        '6281244910021',
      );
      expect(
        WhatsAppBillingHelper.normalizeIndonesianPhone('+62 857 1903 8899'),
        '6285719038899',
      );
      expect(
        WhatsAppBillingHelper.normalizeIndonesianPhone('82188773310'),
        '6282188773310',
      );
      expect(WhatsAppBillingHelper.normalizeIndonesianPhone('1234'), isNull);
    });

    test('builds wa.me URI with guest link and IDR amount', () {
      final uri = WhatsAppBillingHelper.buildWhatsAppUri(
        rawPhone: '0812-4491-0021',
        memberName: 'Budi Santoso',
        billTitle: 'Makan Malam Bareng',
        amountOwed: 80000,
        guestUrl: 'http://localhost:8080/guest/bill/abc-123',
        paymentInfo: 'BCA 8820-4910',
      );

      expect(uri, isNotNull);
      expect(uri!.host, 'wa.me');
      expect(uri.path, '/6281244910021');
      final text = uri.queryParameters['text']!;
      expect(text, contains('Budi Santoso'));
      expect(text, contains('Rp 80.000'));
      expect(text, contains('http://localhost:8080/guest/bill/abc-123'));
      expect(text, contains('BCA 8820-4910'));
    });
  });
}
