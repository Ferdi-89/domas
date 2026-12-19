import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/features/shopping_lists/domain/shopping_list.dart';

void main() {
  group('ShoppingItem & ShoppingListCalculator', () {
    test('effectivePrice prefers actualPrice over estimatedPrice', () {
      const pending = ShoppingItem(
        id: 1,
        shoppingListId: 10,
        name: 'Beras 5kg',
        estimatedPrice: 70000,
      );
      final purchased = pending.copyWith(
        actualPrice: 68500,
        isPurchased: true,
      );

      expect(pending.effectivePrice, 70000);
      expect(purchased.effectivePrice, 68500);
    });

    test('summarize calculates totals and pending counts accurately', () {
      const items = [
        ShoppingItem(
          id: 1,
          shoppingListId: 10,
          name: 'Bayar Listrik',
          estimatedPrice: 120000,
          actualPrice: 125000,
          isPurchased: true,
        ),
        ShoppingItem(
          id: 2,
          shoppingListId: 10,
          name: 'Kertas HVS A4',
          estimatedPrice: 45000,
          isPurchased: false,
        ),
        ShoppingItem(
          id: 3,
          shoppingListId: 10,
          name: 'Air Galon',
          estimatedPrice: 20000,
          isPurchased: false,
        ),
      ];

      final summary = ShoppingListCalculator.summarize(items);
      expect(summary.totalItems, 3);
      expect(summary.purchasedItems, 1);
      expect(summary.pendingItems, 2);
      expect(summary.totalEstimated, 185000);
      expect(summary.totalPurchasedActual, 125000);
    });
  });
}
