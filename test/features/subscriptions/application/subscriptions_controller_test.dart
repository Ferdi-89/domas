import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/core/providers/period_provider.dart';
import 'package:inisiator/features/accounts/application/accounts_providers.dart';
import 'package:inisiator/features/auth/application/auth_providers.dart';
import 'package:inisiator/features/auth/domain/user_profile.dart';
import 'package:inisiator/features/subscriptions/application/subscriptions_providers.dart';
import 'package:inisiator/features/subscriptions/domain/subscription.dart';
import 'package:inisiator/features/transactions/application/transactions_providers.dart';
import 'package:inisiator/features/transactions/domain/ledger_transaction.dart';

import '../../accounts/application/accounts_and_transactions_test.dart';
import '../../auth/application/auth_controller_test.dart';

void main() {
  group('SubscriptionsController Integration', () {
    test('create and paySubscription record expense tx, deduct account, and advance nextDueDate',
        () async {
      final now = DateTime.now();
      final dueSoon = DateTime(now.year, now.month, now.day).add(
        const Duration(days: 2),
      );
      final store = InMemoryLedgerStore();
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
          subscriptionsRepositoryProvider
              .overrideWithValue(FakeSubscriptionsRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(now.year, now.month);
      await container.read(accountsControllerProvider.notifier).refresh();
      await container.read(transactionsControllerProvider.notifier).refresh();
      await container.read(subscriptionsControllerProvider.notifier).refresh();

      final savedOk = await container
          .read(subscriptionsControllerProvider.notifier)
          .saveSubscription(
            serviceName: 'WiFi Kosan',
            categoryId: 1,
            accountId: 2,
            amount: 150000,
            billingCycle: BillingCycle.monthly,
            dueDay: dueSoon.day,
            nextDueDate: dueSoon,
          );
      expect(savedOk, isTrue);

      // Verify H-3 alert triggers immediately
      final dueAlerts = container.read(dueSubscriptionsAlertsProvider);
      expect(dueAlerts.length, 1);
      expect(dueAlerts.first.subscription.serviceName, 'WiFi Kosan');

      final sub = container.read(subscriptionsControllerProvider).subscriptions.first;
      final payRes = await container
          .read(subscriptionsControllerProvider.notifier)
          .paySubscription(subscription: sub, accountId: 2);

      expect(payRes, isNotNull);
      expect(
        payRes!.subscription.nextDueDate,
        SubscriptionStatusEvaluator.advanceNextDueDate(
          currentDueDate: dueSoon,
          cycle: BillingCycle.monthly,
          dueDay: dueSoon.day,
        ),
      );

      final txs = container.read(transactionsControllerProvider).transactions;
      expect(txs.length, 1);
      expect(txs.first.source, TransactionSource.subscription);
      expect(txs.first.amount, 150000);

      final gopay = container
          .read(accountsControllerProvider)
          .accounts
          .firstWhere((a) => a.id == 2);
      expect(gopay.balance, 100000);
    });
  });
}
