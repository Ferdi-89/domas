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

  /// Mengambil daftar transaksi pengeluaran yang terhubung langsung ke [budget]
  /// pada periode bulan & tahun anggaran tersebut, terurut dari yang terbaru.
  static List<LedgerTransaction> transactionsForBudget(
    Budget budget,
    List<LedgerTransaction> transactions,
  ) {
    final matched = transactions
        .where(
          (tx) =>
              tx.type == TransactionType.expense &&
              tx.budgetId == budget.id &&
              tx.transactionDate.year == budget.year &&
              tx.transactionDate.month == budget.month,
        )
        .toList(growable: false);

    matched.sort((a, b) {
      final dateCmp = b.transactionDate.compareTo(a.transactionDate);
      return dateCmp != 0 ? dateCmp : b.id.compareTo(a.id);
    });
    return matched;
  }

  static BudgetEvaluation evaluateBudget(
    Budget budget,
    List<LedgerTransaction> transactions,
  ) {
    final matched = transactionsForBudget(budget, transactions);
    double spent = 0;
    for (final tx in matched) {
      spent += tx.amount;
    }

    final ratio = budget.limitAmount > 0 ? spent / budget.limitAmount : 0.0;
    return BudgetEvaluation(
      budget: budget,
      spentAmount: spent,
      ratio: ratio,
      remainingAmount: budget.limitAmount - spent,
      status: evaluateStatus(ratio),
      transactionCount: matched.length,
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

  /// Menghitung pratinjau dampak pengeluaran baru/ubah terhadap budget yang dipilih (`UC-14`).
  static BudgetImpactPreview? previewExpenseImpact({
    required List<Budget> budgets,
    required List<LedgerTransaction> transactions,
    int? budgetId,
    required double newAmount,
    required DateTime transactionDate,
    LedgerTransaction? editingExisting,
  }) {
    if (budgetId == null) return null;

    final matchingBudget = budgets
        .where(
          (b) =>
              b.id == budgetId &&
              b.year == transactionDate.year &&
              b.month == transactionDate.month,
        )
        .firstOrNull;
    if (matchingBudget == null) return null;

    final before = evaluateBudget(matchingBudget, transactions);

    double previousSameBucket = 0;
    if (editingExisting != null &&
        editingExisting.type == TransactionType.expense &&
        editingExisting.budgetId == matchingBudget.id &&
        editingExisting.transactionDate.year == transactionDate.year &&
        editingExisting.transactionDate.month == transactionDate.month) {
      previousSameBucket = editingExisting.amount;
    }

    final nextSpent = (before.spentAmount - previousSameBucket + newAmount)
        .clamp(0.0, double.infinity);
    final nextRatio = matchingBudget.limitAmount > 0
        ? nextSpent / matchingBudget.limitAmount
        : 0.0;

    final after = BudgetEvaluation(
      budget: matchingBudget,
      spentAmount: nextSpent,
      ratio: nextRatio,
      remainingAmount: matchingBudget.limitAmount - nextSpent,
      status: evaluateStatus(nextRatio),
      transactionCount: before.transactionCount +
          (previousSameBucket == 0 && newAmount > 0 ? 1 : 0),
    );

    return BudgetImpactPreview(before: before, after: after);
  }
}
