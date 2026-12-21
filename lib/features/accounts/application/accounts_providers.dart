import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../data/firestore_accounts_repository.dart';
import '../domain/accounts_repository.dart';
import '../domain/cash_account.dart';

enum AccountFilterTab { all, bank, eWallet, cashAndInvestment }

class AccountsState {
  const AccountsState({
    this.accounts = const <CashAccount>[],
    this.transfers = const <AccountTransfer>[],
    this.selectedFilter = AccountFilterTab.all,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  final List<CashAccount> accounts;
  final List<AccountTransfer> transfers;
  final AccountFilterTab selectedFilter;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  AccountLiquiditySummary get summary =>
      AccountLedgerCalculator.summarize(accounts);

  List<CashAccount> get filteredAccounts {
    switch (selectedFilter) {
      case AccountFilterTab.all:
        return accounts;
      case AccountFilterTab.bank:
        return accounts
            .where((a) => a.type == AccountType.bank)
            .toList(growable: false);
      case AccountFilterTab.eWallet:
        return accounts
            .where((a) => a.type == AccountType.eWallet)
            .toList(growable: false);
      case AccountFilterTab.cashAndInvestment:
        return accounts
            .where(
              (a) =>
                  a.type == AccountType.cash ||
                  a.type == AccountType.investment,
            )
            .toList(growable: false);
    }
  }

  AccountsState copyWith({
    List<CashAccount>? accounts,
    List<AccountTransfer>? transfers,
    AccountFilterTab? selectedFilter,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AccountsState(
      accounts: accounts ?? this.accounts,
      transfers: transfers ?? this.transfers,
      selectedFilter: selectedFilter ?? this.selectedFilter,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final accountsRepositoryProvider = Provider<AccountsRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final auth = ref.watch(firebaseAuthProvider);
  if (firestore == null || auth == null) {
    return const UnconfiguredAccountsRepository();
  }
  return FirestoreAccountsRepository(firestore, auth);
});

class AccountsController extends Notifier<AccountsState> {
  AccountsRepository get _repository => ref.read(accountsRepositoryProvider);

  @override
  AccountsState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    ref.watch(accountsRepositoryProvider);

    if (user == null) {
      return const AccountsState();
    }

    Future<void>.microtask(refresh);
    return const AccountsState(isLoading: true);
  }

  void setFilter(AccountFilterTab tab) {
    state = state.copyWith(selectedFilter: tab);
  }

  void clearMessages() {
    if (state.errorMessage != null || state.infoMessage != null) {
      state = state.copyWith(clearError: true, clearInfo: true);
    }
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _repository.fetchAccounts(),
        _repository.fetchTransfers(),
      ]);
      state = state.copyWith(
        accounts: results[0] as List<CashAccount>,
        transfers: results[1] as List<AccountTransfer>,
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

  Future<bool> saveAccount({
    int? editingId,
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    if (name.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Nama sumber dana wajib diisi.');
      return false;
    }
    if (balance < 0 || minimumThreshold < 0) {
      state = state.copyWith(
        errorMessage: 'Saldo dan batas minimum tidak boleh bernilai negatif.',
      );
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      if (editingId == null) {
        await _repository.createAccount(
          name: name,
          type: type,
          accountNumber: accountNumber,
          balance: balance,
          minimumThreshold: minimumThreshold,
          isActive: isActive,
        );
      } else {
        await _repository.updateAccount(
          id: editingId,
          name: name,
          type: type,
          accountNumber: accountNumber,
          balance: balance,
          minimumThreshold: minimumThreshold,
          isActive: isActive,
        );
      }

      final accounts = await _repository.fetchAccounts();
      state = state.copyWith(
        accounts: accounts,
        isSubmitting: false,
        infoMessage: editingId == null
            ? 'Sumber dana berhasil ditambahkan.'
            : 'Sumber dana berhasil diperbarui.',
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

  Future<bool> deleteAccount(int id) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      await _repository.deleteAccount(id);
      final accounts = await _repository.fetchAccounts();
      state = state.copyWith(
        accounts: accounts,
        isSubmitting: false,
        infoMessage: 'Sumber dana berhasil dihapus.',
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

  Future<bool> transfer({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  }) async {
    final from = state.accounts.where((a) => a.id == fromAccountId).firstOrNull;
    final to = state.accounts.where((a) => a.id == toAccountId).firstOrNull;
    final validationError = AccountLedgerCalculator.validateTransfer(
      fromAccount: from,
      toAccount: to,
      amount: amount,
    );
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.transferBetweenAccounts(
        fromAccountId: fromAccountId,
        toAccountId: toAccountId,
        amount: amount,
        note: note,
      );
      final results = await Future.wait([
        _repository.fetchAccounts(),
        _repository.fetchTransfers(),
      ]);
      state = state.copyWith(
        accounts: results[0] as List<CashAccount>,
        transfers: results[1] as List<AccountTransfer>,
        isSubmitting: false,
        infoMessage: 'Pemindahbukuan antar akun berhasil diproses.',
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

final accountsControllerProvider =
    NotifierProvider<AccountsController, AccountsState>(
  AccountsController.new,
);
