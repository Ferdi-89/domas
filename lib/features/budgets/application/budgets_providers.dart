import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/period_provider.dart';
import '../../auth/application/auth_providers.dart';
import '../../shopping_lists/application/shopping_lists_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../data/firestore_budgets_repository.dart';
import '../domain/budget.dart';
import '../domain/budget_alert_evaluator.dart';
import '../domain/budgets_repository.dart';

class BudgetsState {
  const BudgetsState({
    this.budgets = const <Budget>[],
    this.categoryFilterId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  final List<Budget> budgets;
  final int? categoryFilterId;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  BudgetsState copyWith({
    List<Budget>? budgets,
    int? categoryFilterId,
    bool clearCategoryFilter = false,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return BudgetsState(
      budgets: budgets ?? this.budgets,
      categoryFilterId: clearCategoryFilter
          ? null
          : (categoryFilterId ?? this.categoryFilterId),
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final budgetsRepositoryProvider = Provider<BudgetsRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final auth = ref.watch(firebaseAuthProvider);
  if (firestore == null || auth == null) {
    return const UnconfiguredBudgetsRepository();
  }
  return FirestoreBudgetsRepository(firestore, auth);
});

class BudgetsController extends Notifier<BudgetsState> {
  BudgetsRepository get _repository => ref.read(budgetsRepositoryProvider);

  @override
  BudgetsState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final period = ref.watch(ledgerPeriodProvider);
    ref.watch(budgetsRepositoryProvider);

    if (user == null) {
      return const BudgetsState();
    }

    Future<void>.microtask(() => refresh(period: period));
    return const BudgetsState(isLoading: true);
  }

  void setCategoryFilter(int? categoryId) {
    state = state.copyWith(
      categoryFilterId: categoryId,
      clearCategoryFilter: categoryId == null,
    );
  }

  void clearMessages() {
    if (state.errorMessage != null || state.infoMessage != null) {
      state = state.copyWith(clearError: true, clearInfo: true);
    }
  }

  Future<void> refresh({LedgerPeriod? period}) async {
    final activePeriod = period ?? ref.read<LedgerPeriod>(ledgerPeriodProvider);
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final list = await _repository.fetchBudgets(
        year: activePeriod.year,
        month: activePeriod.month,
      );
      final keepFilter =
          state.categoryFilterId != null &&
          list.any((b) => b.categoryId == state.categoryFilterId);
      state = state.copyWith(
        budgets: list,
        clearCategoryFilter: !keepFilter,
        isLoading: false,
      );
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(isLoading: false, errorMessage: failure.message);
    }
  }

  Future<List<Budget>> fetchBudgetsForPeriod(int year, int month) {
    final activePeriod = ref.read(ledgerPeriodProvider);
    if (activePeriod.year == year && activePeriod.month == month) {
      return Future<List<Budget>>.value(state.budgets);
    }
    return _repository.fetchBudgets(year: year, month: month);
  }

  Future<bool> saveBudget({
    int? editingId,
    required String name,
    int? categoryId,
    required double limitAmount,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      state = state.copyWith(errorMessage: 'Nama anggaran wajib diisi.');
      return false;
    }

    if (limitAmount <= 0) {
      state = state.copyWith(
        errorMessage: 'Plafon budget harus lebih besar dari Rp 0.',
      );
      return false;
    }

    final activePeriod = ref.read<LedgerPeriod>(ledgerPeriodProvider);

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      if (editingId == null) {
        await _repository.createBudget(
          name: trimmedName,
          categoryId: categoryId,
          limitAmount: limitAmount,
          month: activePeriod.month,
          year: activePeriod.year,
        );
      } else {
        await _repository.updateBudget(
          id: editingId,
          name: trimmedName,
          categoryId: categoryId,
          limitAmount: limitAmount,
        );
      }

      final updated = await _repository.fetchBudgets(
        year: activePeriod.year,
        month: activePeriod.month,
      );
      final keepFilter =
          state.categoryFilterId != null &&
          updated.any((b) => b.categoryId == state.categoryFilterId);
      state = state.copyWith(
        budgets: updated,
        clearCategoryFilter: !keepFilter,
        isSubmitting: false,
        infoMessage: editingId == null
            ? 'Anggaran "$trimmedName" berhasil dibuat.'
            : 'Anggaran "$trimmedName" berhasil diperbarui.',
      );
      return true;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    }
  }

  Future<bool> deleteBudget(int id) async {
    final activePeriod = ref.read<LedgerPeriod>(ledgerPeriodProvider);
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      await _repository.deleteBudget(id);
      final updated = await _repository.fetchBudgets(
        year: activePeriod.year,
        month: activePeriod.month,
      );
      if (ref.read(transactionsControllerProvider).budgetFilterId == id) {
        ref.read(transactionsControllerProvider.notifier).setBudgetFilter(null);
      }
      await Future.wait([
        ref
            .read(transactionsControllerProvider.notifier)
            .refresh(period: activePeriod),
        ref.read(shoppingListsControllerProvider.notifier).refresh(),
      ]);
      final keepFilter =
          state.categoryFilterId != null &&
          updated.any((b) => b.categoryId == state.categoryFilterId);
      state = state.copyWith(
        budgets: updated,
        clearCategoryFilter: !keepFilter,
        isSubmitting: false,
        infoMessage: 'Budget berhasil dihapus.',
      );
      return true;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return false;
    }
  }
}

final budgetsControllerProvider =
    NotifierProvider<BudgetsController, BudgetsState>(BudgetsController.new);

/// Evaluasi real-time seluruh budget periode aktif terhadap transaksi aktual.
final budgetsPeriodSummaryProvider = Provider<BudgetsPeriodSummary>((ref) {
  final budgets = ref.watch(budgetsControllerProvider.select((s) => s.budgets));
  final transactions = ref.watch(
    transactionsControllerProvider.select((s) => s.transactions),
  );
  return BudgetAlertEvaluator.evaluateAll(budgets, transactions);
});
