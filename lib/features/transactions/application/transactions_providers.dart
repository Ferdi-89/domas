import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/providers/period_provider.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../accounts/domain/cash_account.dart';
import '../../auth/application/auth_providers.dart';
import '../data/firestore_transactions_repository.dart';
import '../domain/ledger_transaction.dart';
import '../domain/transactions_repository.dart';

class TransactionsState {
  const TransactionsState({
    this.categories = const <TransactionCategory>[],
    this.transactions = const <LedgerTransaction>[],
    this.typeFilter,
    this.categoryFilterId,
    this.accountFilterId,
    this.budgetFilterId,
    this.searchQuery = '',
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  final List<TransactionCategory> categories;
  final List<LedgerTransaction> transactions;
  final TransactionType? typeFilter;
  final int? categoryFilterId;
  final int? accountFilterId;
  final int? budgetFilterId;
  final String searchQuery;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  Map<int, TransactionCategory> get categoriesById => {
        for (final category in categories) category.id: category,
      };

  List<TransactionCategory> categoriesForType(TransactionType type) =>
      categories.where((c) => c.type == type).toList(growable: false);

  TransactionSummary get periodSummary =>
      TransactionCalculator.summarize(transactions);

  List<LedgerTransaction> filteredTransactions(
    Map<int, CashAccount> accountsById,
  ) {
    return TransactionCalculator.filter(
      transactions: transactions,
      type: typeFilter,
      categoryId: categoryFilterId,
      accountId: accountFilterId,
      budgetId: budgetFilterId,
      searchQuery: searchQuery,
      categoriesById: categoriesById,
      accountsById: accountsById,
    );
  }

  TransactionsState copyWith({
    List<TransactionCategory>? categories,
    List<LedgerTransaction>? transactions,
    TransactionType? typeFilter,
    bool clearTypeFilter = false,
    int? categoryFilterId,
    bool clearCategoryFilter = false,
    int? accountFilterId,
    bool clearAccountFilter = false,
    int? budgetFilterId,
    bool clearBudgetFilter = false,
    String? searchQuery,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return TransactionsState(
      categories: categories ?? this.categories,
      transactions: transactions ?? this.transactions,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      categoryFilterId: clearCategoryFilter
          ? null
          : (categoryFilterId ?? this.categoryFilterId),
      accountFilterId:
          clearAccountFilter ? null : (accountFilterId ?? this.accountFilterId),
      budgetFilterId:
          clearBudgetFilter ? null : (budgetFilterId ?? this.budgetFilterId),
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final transactionsRepositoryProvider = Provider<TransactionsRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final auth = ref.watch(firebaseAuthProvider);
  if (firestore == null || auth == null) {
    return const UnconfiguredTransactionsRepository();
  }
  return FirestoreTransactionsRepository(firestore, auth);
});

class TransactionsController extends Notifier<TransactionsState> {
  TransactionsRepository get _repository =>
      ref.read(transactionsRepositoryProvider);

  @override
  TransactionsState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    final period = ref.watch(ledgerPeriodProvider);
    ref.watch(transactionsRepositoryProvider);

    if (user == null) {
      return const TransactionsState();
    }

    Future<void>.microtask(() => refresh(period: period));
    return const TransactionsState(isLoading: true);
  }

  void setTypeFilter(TransactionType? type) {
    state = state.copyWith(
      typeFilter: type,
      clearTypeFilter: type == null,
    );
  }

  void setCategoryFilter(int? categoryId) {
    state = state.copyWith(
      categoryFilterId: categoryId,
      clearCategoryFilter: categoryId == null,
    );
  }

  void setAccountFilter(int? accountId) {
    state = state.copyWith(
      accountFilterId: accountId,
      clearAccountFilter: accountId == null,
    );
  }

  void setBudgetFilter(int? budgetId) {
    state = state.copyWith(
      budgetFilterId: budgetId,
      clearBudgetFilter: budgetId == null,
    );
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void clearFilters() {
    state = state.copyWith(
      clearTypeFilter: true,
      clearCategoryFilter: true,
      clearAccountFilter: true,
      clearBudgetFilter: true,
      searchQuery: '',
    );
  }

  void clearMessages() {
    if (state.errorMessage != null || state.infoMessage != null) {
      state = state.copyWith(clearError: true, clearInfo: true);
    }
  }

  Future<void> refresh({LedgerPeriod? period}) async {
    final activePeriod =
        period ?? ref.read<LedgerPeriod>(ledgerPeriodProvider);
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final results = await Future.wait([
        _repository.fetchCategories(),
        _repository.fetchTransactions(
          year: activePeriod.year,
          month: activePeriod.month,
        ),
      ]);
      state = state.copyWith(
        categories: results[0] as List<TransactionCategory>,
        transactions: results[1] as List<LedgerTransaction>,
        isLoading: false,
      );
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isLoading: false,
        errorMessage: failure.message,
      );
    }
  }

  Future<bool> saveTransaction({
    int? editingId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  }) async {
    final category = state.categoriesById[categoryId];
    final accounts = ref.read(accountsControllerProvider).accounts;
    final account = accountId == null
        ? null
        : accounts.where((a) => a.id == accountId).firstOrNull;

    final validationError = TransactionCalculator.validateTransactionInput(
      type: type,
      amount: amount,
      category: category,
      account: editingId == null ? account : null,
    );
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      return false;
    }

    final effectiveBudgetId = type == TransactionType.expense ? budgetId : null;

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      if (editingId == null) {
        await _repository.recordTransaction(
          categoryId: categoryId,
          type: type,
          amount: amount,
          transactionDate: transactionDate,
          description: description,
          accountId: accountId,
          budgetId: effectiveBudgetId,
        );
      } else {
        await _repository.updateTransaction(
          transactionId: editingId,
          categoryId: categoryId,
          type: type,
          amount: amount,
          transactionDate: transactionDate,
          description: description,
          accountId: accountId,
          budgetId: effectiveBudgetId,
        );
      }

      final activePeriod = ref.read(ledgerPeriodProvider);
      final updatedList = await _repository.fetchTransactions(
        year: activePeriod.year,
        month: activePeriod.month,
      );
      await ref.read(accountsControllerProvider.notifier).refresh();

      state = state.copyWith(
        transactions: updatedList,
        isSubmitting: false,
        infoMessage: editingId == null
            ? 'Transaksi berhasil dicatat.'
            : 'Transaksi berhasil diperbarui.',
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

  Future<bool> deleteTransaction(int transactionId) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.deleteTransaction(transactionId);
      final activePeriod = ref.read(ledgerPeriodProvider);
      final updatedList = await _repository.fetchTransactions(
        year: activePeriod.year,
        month: activePeriod.month,
      );
      await ref.read(accountsControllerProvider.notifier).refresh();

      state = state.copyWith(
        transactions: updatedList,
        isSubmitting: false,
        infoMessage: 'Transaksi berhasil dihapus.',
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

  Future<bool> saveCustomCategory({
    int? editingId,
    required String name,
    required TransactionType type,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(errorMessage: 'Nama kategori wajib diisi.');
      return false;
    }

    if (editingId != null) {
      final existing = state.categoriesById[editingId];
      if (existing != null && existing.isSystem) {
        state = state.copyWith(
          errorMessage: 'Kategori bawaan sistem tidak dapat diubah.',
        );
        return false;
      }
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      if (editingId == null) {
        await _repository.createCustomCategory(name: trimmed, type: type);
      } else {
        await _repository.updateCustomCategory(id: editingId, name: trimmed);
      }

      final categories = await _repository.fetchCategories();
      state = state.copyWith(
        categories: categories,
        isSubmitting: false,
        infoMessage: editingId == null
            ? 'Kategori kustom ditambahkan.'
            : 'Kategori kustom diperbarui.',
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

  Future<bool> deleteCustomCategory(int id) async {
    final existing = state.categoriesById[id];
    if (existing != null && existing.isSystem) {
      state = state.copyWith(
        errorMessage: 'Kategori bawaan sistem tidak dapat dihapus.',
      );
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.deleteCustomCategory(id);
      final categories = await _repository.fetchCategories();
      state = state.copyWith(
        categories: categories,
        isSubmitting: false,
        infoMessage: 'Kategori kustom dihapus.',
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

final transactionsControllerProvider =
    NotifierProvider<TransactionsController, TransactionsState>(
  TransactionsController.new,
);
