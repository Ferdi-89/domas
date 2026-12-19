import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/core/providers/period_provider.dart';
import 'package:inisiator/features/accounts/application/accounts_providers.dart';
import 'package:inisiator/features/auth/application/auth_providers.dart';
import 'package:inisiator/features/auth/domain/user_profile.dart';
import 'package:inisiator/features/budgets/application/budgets_providers.dart';
import 'package:inisiator/features/budgets/domain/budget.dart';
import 'package:inisiator/features/shopping_lists/application/shopping_lists_providers.dart';
import 'package:inisiator/features/transactions/application/transactions_providers.dart';
import 'package:inisiator/features/transactions/domain/ledger_transaction.dart';

import '../../accounts/application/accounts_and_transactions_test.dart';
import '../../auth/application/auth_controller_test.dart';

void main() {
  group('ShoppingListsController & Auto-Deduct Idempotency', () {
    test(
        'markPurchased syncs transactions, budget remaining, and account balance idempotently',
        () async {
      final now = DateTime.now();
      final store = InMemoryLedgerStore()
        ..budgets.add(
          Budget(
            id: 1,
            userId: 'u1',
            categoryId: 1,
            limitAmount: 100000,
            month: now.month,
            year: now.year,
          ),
        );
      final authRepo = FakeAuthRepository(
        initialUser: const UserProfile(
          id: 'u1',
          name: 'Raka Pratama',
          email: 'raka@kampus.id',
        ),
      );
      addTearDown(authRepo.dispose);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          accountsRepositoryProvider
              .overrideWithValue(FakeAccountsRepository(store)),
          transactionsRepositoryProvider
              .overrideWithValue(FakeTransactionsRepository(store)),
          budgetsRepositoryProvider
              .overrideWithValue(FakeBudgetsRepository(store)),
          shoppingListsRepositoryProvider
              .overrideWithValue(FakeShoppingListsRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(now.year, now.month);
      await container.read(accountsControllerProvider.notifier).refresh();
      await container.read(transactionsControllerProvider.notifier).refresh();
      await container.read(budgetsControllerProvider.notifier).refresh();
      await container.read(shoppingListsControllerProvider.notifier).refresh();

      // Create shopping list linked to category 1 & account 2 (GoPay Rp 250.000)
      final createdListOk = await container
          .read(shoppingListsControllerProvider.notifier)
          .saveList(
            title: 'Belanja Mingguan',
            categoryId: 1,
            accountId: 2,
          );
      expect(createdListOk, isTrue);

      final listId =
          container.read(shoppingListsControllerProvider).activeList!.id;

      // Quick-add item
      final addedItemOk = await container
          .read(shoppingListsControllerProvider.notifier)
          .addItem(
            shoppingListId: listId,
            name: 'Kertas HVS A4',
            estimatedPrice: 45000,
          );
      expect(addedItemOk, isTrue);

      final item =
          container.read(shoppingListsControllerProvider).activeItems.first;
      expect(item.isPurchased, isFalse);

      // Mark purchased with actualPrice Rp 48.000
      final firstResult = await container
          .read(shoppingListsControllerProvider.notifier)
          .markPurchased(
            item: item,
            actualPrice: 48000,
            accountId: 2,
            categoryName: 'Makan & Minum',
          );

      expect(firstResult, isNotNull);
      expect(firstResult!.alreadyPurchased, isFalse);
      expect(firstResult.item.isPurchased, isTrue);
      expect(firstResult.item.actualPrice, 48000);

      // Verify exactly 1 shopping_list transaction created
      final txs = container.read(transactionsControllerProvider).transactions;
      expect(txs.length, 1);
      expect(txs.first.source, TransactionSource.shoppingList);
      expect(txs.first.referenceId, '${item.id}');
      expect(txs.first.amount, 48000);

      // Verify GoPay balance deducted (250.000 - 48.000 = 202.000)
      final gopay = container
          .read(accountsControllerProvider)
          .accounts
          .firstWhere((a) => a.id == 2);
      expect(gopay.balance, 202000);

      // Verify budget category 1 real-time spent/remaining
      final budgetSummary = container.read(budgetsPeriodSummaryProvider);
      expect(budgetSummary.totalSpent, 48000);
      expect(budgetSummary.totalRemaining, 52000);

      // Re-calling markPurchased with stale item object is idempotent at repo level
      final repoResult = await container
          .read(shoppingListsRepositoryProvider)
          .markItemPurchased(
            itemId: item.id,
            actualPrice: 48000,
            accountId: 2,
          );
      expect(repoResult.alreadyPurchased, isTrue);

      // Controller call on updated item also stays idempotent
      final updatedItem =
          container.read(shoppingListsControllerProvider).activeItems.first;
      final secondControllerResult = await container
          .read(shoppingListsControllerProvider.notifier)
          .markPurchased(
            item: updatedItem,
            actualPrice: 48000,
            accountId: 2,
          );
      expect(secondControllerResult?.alreadyPurchased, isTrue);

      // No duplicate transaction and no double deduction
      expect(
        container.read(transactionsControllerProvider).transactions.length,
        1,
      );
      expect(
        container
            .read(accountsControllerProvider)
            .accounts
            .firstWhere((a) => a.id == 2)
            .balance,
        202000,
      );
    });
  });
}
