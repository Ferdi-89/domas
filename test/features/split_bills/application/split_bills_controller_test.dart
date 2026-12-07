import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/core/providers/period_provider.dart';
import 'package:inisiator/features/accounts/application/accounts_providers.dart';
import 'package:inisiator/features/auth/application/auth_providers.dart';
import 'package:inisiator/features/auth/domain/user_profile.dart';
import 'package:inisiator/features/split_bills/application/split_bills_providers.dart';
import 'package:inisiator/features/split_bills/domain/bill_calculation_service.dart';
import 'package:inisiator/features/split_bills/domain/split_bill.dart';
import 'package:inisiator/features/split_bills/domain/split_bills_repository.dart';
import 'package:inisiator/features/transactions/application/transactions_providers.dart';
import 'package:inisiator/features/transactions/domain/ledger_transaction.dart';

import '../../accounts/application/accounts_and_transactions_test.dart';
import '../../auth/application/auth_controller_test.dart';

void main() {
  group('SplitBillsController Integration', () {
    test(
        'create, toggleMemberPaid, and completeSplitBill update ledger and stay idempotent',
        () async {
      final now = DateTime.now();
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
          splitBillsRepositoryProvider
              .overrideWithValue(FakeSplitBillsRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(now.year, now.month);
      await container.read(accountsControllerProvider.notifier).refresh();
      await container.read(transactionsControllerProvider.notifier).refresh();
      await container.read(splitBillsControllerProvider.notifier).refresh();

      final createdOk = await container
          .read(splitBillsControllerProvider.notifier)
          .createSplitBill(
            const CreateSplitBillInput(
              title: 'Makan Malam Bareng',
              taxAmount: 10000,
              accountId: 1,
              paymentInfo: 'BCA Kas (8820-4910)',
              members: [
                CalculationMemberInput(
                  key: 'raka',
                  name: 'Raka Pratama',
                  isOwner: true,
                ),
                CalculationMemberInput(
                  key: 'budi',
                  name: 'Budi Santoso',
                  phoneNumber: '081244910021',
                ),
              ],
              items: [
                CalculationItemInput(
                  key: 'sate_raka',
                  name: 'Sate Ayam Raka',
                  unitPrice: 25000,
                  assignedMemberKey: 'raka',
                ),
                CalculationItemInput(
                  key: 'sate_budi',
                  name: 'Sate Ayam Budi',
                  unitPrice: 25000,
                  assignedMemberKey: 'budi',
                ),
              ],
            ),
          );
      expect(createdOk, isTrue);

      var state = container.read(splitBillsControllerProvider);
      expect(state.bills.length, 1);
      final bundle = state.selectedBundle!;
      expect(bundle.bill.totalAmount, 60000);
      expect(bundle.unpaidMemberCount, 1);
      expect(bundle.unpaidReceivableAmount, 30000);

      final budi = bundle.members.firstWhere((m) => m.name == 'Budi Santoso');
      final toggleOk = await container
          .read(splitBillsControllerProvider.notifier)
          .toggleMemberPaid(member: budi, isPaid: true);
      expect(toggleOk, isTrue);

      state = container.read(splitBillsControllerProvider);
      expect(state.selectedBundle!.unpaidMemberCount, 0);
      expect(state.totalCollected, 60000);

      // Complete split bill -> inserts 1 split_bill income transaction and adds to BCA Kas
      final initialBcaBalance = container
          .read(accountsControllerProvider)
          .accounts
          .firstWhere((a) => a.id == 1)
          .balance;

      final firstComplete = await container
          .read(splitBillsControllerProvider.notifier)
          .completeSplitBill(
            splitBillId: bundle.bill.id,
            categoryId: 3,
            accountId: 1,
          );
      expect(firstComplete, isNotNull);
      expect(firstComplete!.alreadySettled, isFalse);
      expect(firstComplete.bill.status, SplitBillStatus.settled);

      final txs = container.read(transactionsControllerProvider).transactions;
      expect(txs.length, 1);
      expect(txs.first.source, TransactionSource.splitBill);
      expect(txs.first.type, TransactionType.income);

      final updatedBcaBalance = container
          .read(accountsControllerProvider)
          .accounts
          .firstWhere((a) => a.id == 1)
          .balance;
      expect(updatedBcaBalance, initialBcaBalance + txs.first.amount);

      // Idempotency check
      final secondComplete = await container
          .read(splitBillsControllerProvider.notifier)
          .completeSplitBill(
            splitBillId: bundle.bill.id,
            categoryId: 3,
            accountId: 1,
          );
      expect(secondComplete?.alreadySettled, isTrue);
      expect(
        container.read(transactionsControllerProvider).transactions.length,
        1,
      );
      expect(
        container
            .read(accountsControllerProvider)
            .accounts
            .firstWhere((a) => a.id == 1)
            .balance,
        updatedBcaBalance,
      );
    });
  });
}
