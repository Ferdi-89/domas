import 'package:flutter_test/flutter_test.dart';
import 'package:domas/features/budgets/domain/budget.dart';
import 'package:domas/features/budgets/domain/budget_alert_evaluator.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';

void main() {
  group('BudgetAlertEvaluator thresholds', () {
    test('evaluates exact boundary ratios accurately', () {
      expect(BudgetAlertEvaluator.evaluateStatus(0.0), BudgetStatus.safe);
      expect(BudgetAlertEvaluator.evaluateStatus(0.799), BudgetStatus.safe);
      expect(BudgetAlertEvaluator.evaluateStatus(0.80), BudgetStatus.warning);
      expect(BudgetAlertEvaluator.evaluateStatus(0.999), BudgetStatus.warning);
      expect(
        BudgetAlertEvaluator.evaluateStatus(1.00),
        BudgetStatus.overbudget,
      );
      expect(
        BudgetAlertEvaluator.evaluateStatus(1.10),
        BudgetStatus.overbudget,
      );
    });

    test('sums matching expense transactions by budgetId and period only', () {
      const budget = Budget(
        id: 1,
        userId: 'u1',
        name: 'Makan Harian',
        categoryId: 1,
        limitAmount: 1000000,
        month: 11,
        year: 2026,
      );

      final txs = <LedgerTransaction>[
        LedgerTransaction(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          budgetId: 1,
          type: TransactionType.expense,
          amount: 799000,
          transactionDate: DateTime(2026, 11, 10),
        ),
        // Same categoryId WITHOUT selecting budgetId should NOT be counted
        LedgerTransaction(
          id: 2,
          userId: 'u1',
          categoryId: 1,
          type: TransactionType.expense,
          amount: 250000,
          transactionDate: DateTime(2026, 11, 11),
        ),
        // Income even with budgetId on same month should be ignored
        LedgerTransaction(
          id: 3,
          userId: 'u1',
          categoryId: 1,
          budgetId: 1,
          type: TransactionType.income,
          amount: 500000,
          transactionDate: DateTime(2026, 11, 12),
        ),
        // Different budgetId should be ignored
        LedgerTransaction(
          id: 4,
          userId: 'u1',
          categoryId: 2,
          budgetId: 2,
          type: TransactionType.expense,
          amount: 300000,
          transactionDate: DateTime(2026, 11, 14),
        ),
        // Different month should be ignored
        LedgerTransaction(
          id: 5,
          userId: 'u1',
          categoryId: 1,
          budgetId: 1,
          type: TransactionType.expense,
          amount: 500000,
          transactionDate: DateTime(2026, 10, 28),
        ),
      ];

      final evalSafe = BudgetAlertEvaluator.evaluateBudget(budget, txs);
      expect(evalSafe.spentAmount, 799000);
      expect(evalSafe.remainingAmount, 201000);
      expect(evalSafe.transactionCount, 1);
      expect(evalSafe.status, BudgetStatus.safe);

      // Transaction with different categoryId but explicitly linked to budget 1 counts!
      final evalWarning = BudgetAlertEvaluator.evaluateBudget(budget, [
        ...txs,
        LedgerTransaction(
          id: 6,
          userId: 'u1',
          categoryId: 2,
          budgetId: 1,
          type: TransactionType.expense,
          amount: 1000,
          transactionDate: DateTime(2026, 11, 15),
        ),
      ]);
      expect(evalWarning.spentAmount, 800000);
      expect(evalWarning.transactionCount, 2);
      expect(evalWarning.status, BudgetStatus.warning);

      // transactionsForBudget returns only matching transactions sorted newest first
      final listed = BudgetAlertEvaluator.transactionsForBudget(budget, [
        ...txs,
        LedgerTransaction(
          id: 6,
          userId: 'u1',
          categoryId: 2,
          budgetId: 1,
          type: TransactionType.expense,
          amount: 1000,
          transactionDate: DateTime(2026, 11, 15),
        ),
      ]);
      expect(listed.map((t) => t.id).toList(), [6, 1]);
    });

    test('evaluateAll aggregates summary and alerts', () {
      final budgets = <Budget>[
        const Budget(
          id: 1,
          userId: 'u1',
          name: 'Makan',
          categoryId: 1,
          limitAmount: 1000000,
          month: 11,
          year: 2026,
        ),
        const Budget(
          id: 2,
          userId: 'u1',
          name: 'Transport',
          categoryId: 2,
          limitAmount: 300000,
          month: 11,
          year: 2026,
        ),
      ];

      final txs = <LedgerTransaction>[
        LedgerTransaction(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          budgetId: 1,
          type: TransactionType.expense,
          amount: 500000,
          transactionDate: DateTime(2026, 11, 5),
        ),
        LedgerTransaction(
          id: 2,
          userId: 'u1',
          categoryId: 2,
          budgetId: 2,
          type: TransactionType.expense,
          amount: 330000,
          transactionDate: DateTime(2026, 11, 6),
        ),
      ];

      final summary = BudgetAlertEvaluator.evaluateAll(budgets, txs);
      expect(summary.totalLimit, 1300000);
      expect(summary.totalSpent, 830000);
      expect(summary.totalRemaining, 470000);
      expect(summary.evaluations.first.budget.id, 2);
      expect(summary.alertEvaluations.length, 1);
      expect(summary.overbudgetEvaluations.length, 1);
    });

    test('previewExpenseImpact detects overbudget and adjusts for edits', () {
      const budget = Budget(
        id: 1,
        userId: 'u1',
        name: 'Makan',
        categoryId: 1,
        limitAmount: 500000,
        month: 11,
        year: 2026,
      );

      final existingTx = LedgerTransaction(
        id: 10,
        userId: 'u1',
        categoryId: 1,
        budgetId: 1,
        type: TransactionType.expense,
        amount: 400000,
        transactionDate: DateTime(2026, 11, 10),
      );

      // Unbudgeted (budgetId == null) returns null impact
      final unbudgetedImpact = BudgetAlertEvaluator.previewExpenseImpact(
        budgets: const [budget],
        transactions: [existingTx],
        budgetId: null,
        newAmount: 150000,
        transactionDate: DateTime(2026, 11, 16),
      );
      expect(unbudgetedImpact, isNull);

      // Adding new 150.000 -> 550.000 (110%) triggers overbudget warning
      final newImpact = BudgetAlertEvaluator.previewExpenseImpact(
        budgets: const [budget],
        transactions: [existingTx],
        budgetId: 1,
        newAmount: 150000,
        transactionDate: DateTime(2026, 11, 16),
      );
      expect(newImpact, isNotNull);
      expect(newImpact!.before.remainingAmount, 100000);
      expect(newImpact.after.remainingAmount, -50000);
      expect(newImpact.after.status, BudgetStatus.overbudget);
      expect(newImpact.triggersOverbudgetWarning, isTrue);

      // Editing existingTx from 400.000 -> 450.000 stays at 90% (warning, not overbudget)
      final editImpact = BudgetAlertEvaluator.previewExpenseImpact(
        budgets: const [budget],
        transactions: [existingTx],
        budgetId: 1,
        newAmount: 450000,
        transactionDate: DateTime(2026, 11, 10),
        editingExisting: existingTx,
      );
      expect(editImpact!.after.spentAmount, 450000);
      expect(editImpact.after.status, BudgetStatus.warning);
      expect(editImpact.triggersOverbudgetWarning, isFalse);
    });
  });
}
