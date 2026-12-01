import '../../transactions/domain/ledger_transaction.dart';
import 'budget.dart';

/// Evaluator murni ambang batas budget (`< 80%` Aman, `80% - 99%` Waspada, `>= 100%` Overbudget).
class BudgetAlertEvaluator {
  const BudgetAlertEvaluator._();

  static const double warningThreshold = 0.8;
  static const double overbudgetThreshold = 1.0;

  static BudgetStatus evaluateStatus(double ratio) {
    if (ratio >= overbudgetThreshold) return BudgetStatus.overbudget;
    if (ratio >= warningThreshold) return BudgetStatus.warning;
    return BudgetStatus.safe;
  }

  static BudgetEvaluation evaluateBudget(
    Budget budget,
    List<LedgerTransaction> transactions,
  ) {
    double spent = 0;
    for (final tx in transactions) {
      if (tx.type == TransactionType.expense &&
          tx.categoryId == budget.categoryId &&
          tx.transactionDate.year == budget.year &&
          tx.transactionDate.month == budget.month) {
        spent += tx.amount;
      }
    }

    final ratio = budget.limitAmount > 0 ? spent / budget.limitAmount : 0.0;
    return BudgetEvaluation(
      budget: budget,
      spentAmount: spent,
      ratio: ratio,
      remainingAmount: budget.limitAmount - spent,
      status: evaluateStatus(ratio),
    );
  }

  static BudgetsPeriodSummary evaluateAll(
    List<Budget> budgets,
    List<LedgerTransaction> transactions,
  ) {
    double totalLimit = 0;
    double totalSpent = 0;
    final evals = <BudgetEvaluation>[];

    for (final budget in budgets) {
      final evaluation = evaluateBudget(budget, transactions);
      evals.add(evaluation);
      totalLimit += budget.limitAmount;
      totalSpent += evaluation.spentAmount;
    }

    evals.sort((a, b) => b.ratio.compareTo(a.ratio));

    return BudgetsPeriodSummary(
      totalLimit: totalLimit,
      totalSpent: totalSpent,
      evaluations: evals,
    );
  }

  /// Menghitung pratinjau dampak pengeluaran baru/ubah terhadap budget kategori terkait (`UC-14`).
  static BudgetImpactPreview? previewExpenseImpact({
    required List<Budget> budgets,
    required List<LedgerTransaction> transactions,
    required int categoryId,
    required double newAmount,
    required DateTime transactionDate,
    LedgerTransaction? editingExisting,
  }) {
    final matchingBudget = budgets
        .where((b) =>
            b.categoryId == categoryId &&
            b.year == transactionDate.year &&
            b.month == transactionDate.month)
        .firstOrNull;
    if (matchingBudget == null) return null;

    final before = evaluateBudget(matchingBudget, transactions);

    double previousSameBucket = 0;
    if (editingExisting != null &&
        editingExisting.type == TransactionType.expense &&
        editingExisting.categoryId == categoryId &&
        editingExisting.transactionDate.year == transactionDate.year &&
        editingExisting.transactionDate.month == transactionDate.month) {
      previousSameBucket = editingExisting.amount;
    }

    final nextSpent =
        (before.spentAmount - previousSameBucket + newAmount).clamp(0.0, double.infinity);
    final nextRatio = matchingBudget.limitAmount > 0
        ? nextSpent / matchingBudget.limitAmount
        : 0.0;

    final after = BudgetEvaluation(
      budget: matchingBudget,
      spentAmount: nextSpent,
      ratio: nextRatio,
      remainingAmount: matchingBudget.limitAmount - nextSpent,
      status: evaluateStatus(nextRatio),
    );

    return BudgetImpactPreview(before: before, after: after);
  }
}
