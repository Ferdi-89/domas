import 'package:flutter_test/flutter_test.dart';
import 'package:domas/features/accounts/domain/cash_account.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';

void main() {
  group('TransactionCalculator', () {
    const makan = TransactionCategory(
      id: 1,
      name: 'Makan & Minum',
      type: TransactionType.expense,
    );
    const ortu = TransactionCategory(
      id: 2,
      name: 'Uang Saku / Ortu',
      type: TransactionType.income,
    );
    const qris = CashAccount(
      id: 10,
      userId: 'u1',
      name: 'QRIS Mandiri',
      type: AccountType.bank,
      balance: 100000,
    );

    final txs = <LedgerTransaction>[
      LedgerTransaction(
        id: 1,
        userId: 'u1',
        categoryId: 1,
        accountId: 10,
        type: TransactionType.expense,
        amount: 25000,
        transactionDate: DateTime(2026, 11, 16),
        description: 'Warteg Bahari',
      ),
      LedgerTransaction(
        id: 2,
        userId: 'u1',
        categoryId: 2,
        accountId: 10,
        type: TransactionType.income,
        amount: 1500000,
        transactionDate: DateTime(2026, 11, 14),
        description: 'Kiriman Bulanan',
      ),
    ];

    test('summarizes income, expense, and net cashflow', () {
      final summary = TransactionCalculator.summarize(txs);
      expect(summary.totalIncome, 1500000);
      expect(summary.totalExpense, 25000);
      expect(summary.netCashflow, 1475000);
      expect(summary.count, 2);
    });

    test('filters by type, category, account, and search query', () {
      final categories = {1: makan, 2: ortu};
      final accounts = {10: qris};

      expect(
        TransactionCalculator.filter(
          transactions: txs,
          type: TransactionType.expense,
          categoriesById: categories,
          accountsById: accounts,
        ).map((t) => t.id),
        [1],
      );

      expect(
        TransactionCalculator.filter(
          transactions: txs,
          searchQuery: 'warteg',
          categoriesById: categories,
          accountsById: accounts,
        ).map((t) => t.id),
        [1],
      );

      expect(
        TransactionCalculator.filter(
          transactions: txs,
          searchQuery: 'uang saku',
          categoriesById: categories,
          accountsById: accounts,
        ).map((t) => t.id),
        [2],
      );

      final txsWithBudget = [
        txs[0].copyWith(budgetId: 7),
        txs[1],
      ];
      expect(
        TransactionCalculator.filter(
          transactions: txsWithBudget,
          budgetId: 7,
          categoriesById: categories,
          accountsById: accounts,
        ).map((t) => t.id),
        [1],
      );
    });

    test('validates amount > 0, category type match, and account balance', () {
      expect(
        TransactionCalculator.validateTransactionInput(
          type: TransactionType.expense,
          amount: 0,
          category: makan,
          account: qris,
        ),
        isNotNull,
      );

      expect(
        TransactionCalculator.validateTransactionInput(
          type: TransactionType.expense,
          amount: 20000,
          category: ortu,
          account: qris,
        ),
        isNotNull,
      );

      expect(
        TransactionCalculator.validateTransactionInput(
          type: TransactionType.expense,
          amount: 250000,
          category: makan,
          account: qris,
        ),
        isNotNull,
      );

      expect(
        TransactionCalculator.validateTransactionInput(
          type: TransactionType.expense,
          amount: 45000,
          category: makan,
          account: qris,
        ),
        isNull,
      );
    });
  });
}
