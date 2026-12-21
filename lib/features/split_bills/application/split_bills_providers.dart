import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../data/firestore_split_bills_repository.dart';
import '../domain/split_bill.dart';
import '../domain/split_bills_repository.dart';

enum SplitBillsFilter {
  all('Semua'),
  unpaid('Belum Lunas'),
  settled('Selesai');

  const SplitBillsFilter(this.label);
  final String label;
}

class SplitBillsState {
  const SplitBillsState({
    this.bills = const <SplitBillBundle>[],
    this.selectedBillId,
    this.filter = SplitBillsFilter.all,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  final List<SplitBillBundle> bills;
  final String? selectedBillId;
  final SplitBillsFilter filter;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  double get totalUnpaidReceivable => bills
      .where((b) => !b.isSettled)
      .fold(0.0, (sum, b) => sum + b.unpaidReceivableAmount);

  int get unpaidDebtorsCount => bills
      .where((b) => !b.isSettled)
      .fold(0, (sum, b) => sum + b.unpaidMemberCount);

  double get totalCollected =>
      bills.fold(0.0, (sum, b) => sum + b.paidCollectedAmount);

  int get settledMembersCount =>
      bills.fold(0, (sum, b) => sum + b.paidMemberCount);

  int get activeBillsCount => bills.where((b) => !b.isSettled).length;

  int get unpaidBillsCount => bills.where((b) => !b.isSettled).length;

  int get settledBillsCount => bills.where((b) => b.isSettled).length;

  List<SplitBillBundle> get filteredBills {
    return switch (filter) {
      SplitBillsFilter.all => bills,
      SplitBillsFilter.unpaid =>
        bills.where((b) => !b.isSettled).toList(growable: false),
      SplitBillsFilter.settled =>
        bills.where((b) => b.isSettled).toList(growable: false),
    };
  }

  SplitBillBundle? get selectedBundle {
    final visible = filteredBills;
    if (visible.isEmpty) {
      if (selectedBillId == null) return null;
      return bills.where((b) => b.bill.id == selectedBillId).firstOrNull;
    }
    if (selectedBillId != null) {
      final matched =
          visible.where((b) => b.bill.id == selectedBillId).firstOrNull;
      if (matched != null) return matched;
    }
    return visible.first;
  }

  SplitBillsState copyWith({
    List<SplitBillBundle>? bills,
    String? selectedBillId,
    bool clearSelectedBill = false,
    SplitBillsFilter? filter,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return SplitBillsState(
      bills: bills ?? this.bills,
      selectedBillId:
          clearSelectedBill ? null : (selectedBillId ?? this.selectedBillId),
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final splitBillsRepositoryProvider = Provider<SplitBillsRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final auth = ref.watch(firebaseAuthProvider);
  if (firestore == null || auth == null) {
    return const UnconfiguredSplitBillsRepository();
  }
  return FirestoreSplitBillsRepository(firestore, auth);
});

class SplitBillsController extends Notifier<SplitBillsState> {
  SplitBillsRepository get _repository => ref.read(splitBillsRepositoryProvider);

  @override
  SplitBillsState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    ref.watch(splitBillsRepositoryProvider);

    if (user == null) {
      return const SplitBillsState();
    }

    Future<void>.microtask(refresh);
    return const SplitBillsState(isLoading: true);
  }

  void setFilter(SplitBillsFilter filter) {
    state = state.copyWith(filter: filter, clearError: true);
  }

  void selectBill(String? billId) {
    if (billId == null) {
      state = state.copyWith(clearSelectedBill: true);
    } else {
      state = state.copyWith(selectedBillId: billId);
    }
  }

  void clearFeedback() {
    if (state.errorMessage != null || state.infoMessage != null) {
      state = state.copyWith(clearError: true, clearInfo: true);
    }
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final bills = await _repository.fetchSplitBills();
      state = state.copyWith(
        bills: bills,
        selectedBillId: state.selectedBillId ?? bills.firstOrNull?.bill.id,
        isLoading: false,
      );
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(isLoading: false, errorMessage: failure.message);
    }
  }

  Future<bool> createSplitBill(CreateSplitBillInput input) async {
    if (input.title.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Judul acara patungan wajib diisi.');
      return false;
    }
    if (input.members.isEmpty) {
      state = state.copyWith(errorMessage: 'Minimal harus ada 1 peserta.');
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final created = await _repository.createSplitBill(input);
      final bills = await _repository.fetchSplitBills();
      state = state.copyWith(
        bills: bills,
        selectedBillId: created.bill.id,
        filter: SplitBillsFilter.all,
        isSubmitting: false,
        infoMessage:
            'Split bill "${created.bill.title}" dibuat (${CurrencyFormatter.formatIdr(created.bill.totalAmount)}).',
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

  Future<bool> toggleMemberPaid({
    required SplitBillMember member,
    required bool isPaid,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.toggleMemberPaid(
        memberId: member.id,
        isPaid: isPaid,
      );
      final bills = await _repository.fetchSplitBills();
      state = state.copyWith(
        bills: bills,
        isSubmitting: false,
        infoMessage: isPaid
            ? '${member.name} ditandai sudah melunasi ${CurrencyFormatter.formatIdr(member.amountOwed)}.'
            : 'Status bayar ${member.name} dikembalikan ke belum lunas.',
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

  /// Menutup Split Bill melalui RPC atomik `complete_split_bill` (`UC-27`),
  /// lalu menyegarkan daftar transaksi dan saldo akun kas secara real-time.
  Future<CompleteSplitBillResult?> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final result = await _repository.completeSplitBill(
        splitBillId: splitBillId,
        categoryId: categoryId,
        accountId: accountId,
      );

      final bills = await _repository.fetchSplitBills();
      if (!result.alreadySettled) {
        await Future.wait([
          ref.read(transactionsControllerProvider.notifier).refresh(),
          ref.read(accountsControllerProvider.notifier).refresh(),
        ]);
      }

      final amountText = result.transaction != null
          ? ' dan mencatat pemasukan ${CurrencyFormatter.formatIdr(result.transaction!.amount)}'
          : '';
      state = state.copyWith(
        bills: bills,
        selectedBillId: splitBillId,
        isSubmitting: false,
        infoMessage: result.alreadySettled
            ? 'Acara "${result.bill.title}" sudah berstatus selesai (idempoten).'
            : 'Acara "${result.bill.title}" ditutup$amountText.',
      );
      return result;
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: failure.message,
      );
      return null;
    }
  }

  Future<bool> deleteSplitBill(String splitBillId) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      await _repository.deleteSplitBill(splitBillId);
      final bills = await _repository.fetchSplitBills();
      state = state.copyWith(
        bills: bills,
        selectedBillId: bills.firstOrNull?.bill.id,
        clearSelectedBill: bills.isEmpty,
        isSubmitting: false,
        infoMessage: 'Data split bill dihapus.',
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

final splitBillsControllerProvider =
    NotifierProvider<SplitBillsController, SplitBillsState>(
  SplitBillsController.new,
);
