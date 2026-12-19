import 'budget.dart';

/// Kontrak repositori anggaran bulanan (`public.budgets`, `UC-09` - `UC-12`).
abstract interface class BudgetsRepository {
  Future<List<Budget>> fetchBudgets({
    required int year,
    required int month,
  });

  Future<Budget> createBudget({
    required String name,
    int? categoryId,
    required double limitAmount,
    required int month,
    required int year,
  });

  Future<Budget> updateBudget({
    required int id,
    required String name,
    int? categoryId,
    required double limitAmount,
  });

  Future<void> deleteBudget(int id);
}
