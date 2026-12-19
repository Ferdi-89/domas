import 'package:flutter_test/flutter_test.dart';
import 'package:inisiator/features/accounts/domain/cash_account.dart';
import 'package:inisiator/features/reports/domain/financial_report_calculator.dart';
import 'package:inisiator/features/transactions/domain/ledger_transaction.dart';

void main() {
  group('FinancialReportCalculator & CSV Export', () {
    final categoriesById = <int, TransactionCategory>{
      1: const TransactionCategory(
        id: 1,
        name: 'Makan & Minum',
        type: TransactionType.expense,
      ),
      2: const TransactionCategory(
        id: 2,
        name: 'Transportasi',
        type: TransactionType.expense,
      ),
      3: const TransactionCategory(
        id: 3,
        name: 'Uang Saku / Ortu',
        type: TransactionType.income,
      ),
    };

    final accountsById = <int, CashAccount>{
      1: const CashAccount(
        id: 1,
        userId: 'u1',
        name: 'BCA Kas',
        type: AccountType.bank,
        balance: 1000000,
      ),
    };

    test('computes weekly buckets, category breakdown ranking, and vs previous month delta',
        () {
      final txs = [
        // Previous month (Oct 2026) expense in cat 1 = 100.000
        LedgerTransaction(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          accountId: 1,
          type: TransactionType.expense,
          amount: 100000,
          transactionDate: DateTime(2026, 10, 10),
        ),
        // Nov M1 (Nov 2) income 1.000.000 & expense cat 1 = 80.000 (-20% vs Oct!)
        LedgerTransaction(
          id: 2,
          userId: 'u1',
          categoryId: 3,
          accountId: 1,
          type: TransactionType.income,
          amount: 1000000,
          transactionDate: DateTime(2026, 11, 2),
          description: 'Kiriman "Bulanan", Orang Tua',
        ),
        LedgerTransaction(
          id: 3,
          userId: 'u1',
          categoryId: 1,
          accountId: 1,
          type: TransactionType.expense,
          amount: 80000,
          transactionDate: DateTime(2026, 11, 5),
        ),
        // Nov M3 (Nov 18) expense cat 2 = 20.000 (new vs Oct -> deltaPercent null)
        LedgerTransaction(
          id: 4,
          userId: 'u1',
          categoryId: 2,
          accountId: 1,
          type: TransactionType.expense,
          amount: 20000,
          transactionDate: DateTime(2026, 11, 18),
        ),
      ];

      final report = FinancialReportCalculator.compute(
        transactions: txs,
        categoriesById: categoriesById,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 30),
      );

      expect(report.totalIncome, 1000000);
      expect(report.totalExpense, 100000);
      expect(report.netSurplus, 900000);
      expect(report.savingsRatio, closeTo(0.9, 0.0001));
      expect(report.averageWeeklyExpense, 25000);

      expect(report.weeklyBuckets[0].income, 1000000);
      expect(report.weeklyBuckets[0].expense, 80000);
      expect(report.weeklyBuckets[2].expense, 20000);

      expect(report.categoryBreakdowns.length, 2);
      expect(report.categoryBreakdowns[0].categoryId, 1);
      expect(report.categoryBreakdowns[0].percentageRounded, 80);
      expect(report.categoryBreakdowns[0].deltaPercent, closeTo(-20.0, 0.01));

      expect(report.categoryBreakdowns[1].categoryId, 2);
      expect(report.categoryBreakdowns[1].percentageRounded, 20);
      expect(report.categoryBreakdowns[1].deltaPercent, isNull);

      final csv = FinancialReportCalculator.generateCsv(
        report: report,
        categoriesById: categoriesById,
        accountsById: accountsById,
      );
      expect(csv, contains('LAPORAN KEUANGAN INISIATOR'));
      expect(csv, contains('Total Pemasukan,1000000'));
      expect(csv, contains('"Kiriman ""Bulanan"", Orang Tua"'));
    });
  });
}
