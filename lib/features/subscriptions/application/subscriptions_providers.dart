import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../data/firestore_subscriptions_repository.dart';
import '../domain/subscription.dart';
import '../domain/subscriptions_repository.dart';

class SubscriptionsState {
  const SubscriptionsState({
    this.subscriptions = const <Subscription>[],
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.infoMessage,
  });

  final List<Subscription> subscriptions;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? infoMessage;

  SubscriptionsSummary get summary =>
      SubscriptionStatusEvaluator.summarize(subscriptions);

  SubscriptionsState copyWith({
    List<Subscription>? subscriptions,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return SubscriptionsState(
      subscriptions: subscriptions ?? this.subscriptions,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }
}

final subscriptionsRepositoryProvider =
    Provider<SubscriptionsRepository>((ref) {
  final firestore = ref.watch(firestoreProvider);
  final auth = ref.watch(firebaseAuthProvider);
  if (firestore == null || auth == null) {
    return const UnconfiguredSubscriptionsRepository();
  }
  return FirestoreSubscriptionsRepository(firestore, auth);
});

class SubscriptionsController extends Notifier<SubscriptionsState> {
  SubscriptionsRepository get _repository =>
      ref.read(subscriptionsRepositoryProvider);

  @override
  SubscriptionsState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    ref.watch(subscriptionsRepositoryProvider);

    if (user == null) {
      return const SubscriptionsState();
    }

    Future<void>.microtask(refresh);
    return const SubscriptionsState(isLoading: true);
  }

  void clearFeedback() {
    if (state.errorMessage != null || state.infoMessage != null) {
      state = state.copyWith(clearError: true, clearInfo: true);
    }
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repository.fetchSubscriptions();
      state = state.copyWith(subscriptions: list, isLoading: false);
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(isLoading: false, errorMessage: failure.message);
    }
  }

  Future<bool> saveSubscription({
    int? editingId,
    required String serviceName,
    required int categoryId,
    int? accountId,
    required double amount,
    required BillingCycle billingCycle,
    required int dueDay,
    required DateTime nextDueDate,
    int reminderDaysBefore = 3,
    bool isActive = true,
  }) async {
    if (serviceName.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Nama layanan langganan wajib diisi.');
      return false;
    }
    if (amount <= 0) {
      state = state.copyWith(errorMessage: 'Nominal langganan harus > Rp 0.');
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      if (editingId == null) {
        await _repository.createSubscription(
          serviceName: serviceName,
          categoryId: categoryId,
          accountId: accountId,
          amount: amount,
          billingCycle: billingCycle,
          dueDay: dueDay,
          nextDueDate: nextDueDate,
          reminderDaysBefore: reminderDaysBefore,
          isActive: isActive,
        );
      } else {
        await _repository.updateSubscription(
          id: editingId,
          serviceName: serviceName,
          categoryId: categoryId,
          accountId: accountId,
          amount: amount,
          billingCycle: billingCycle,
          dueDay: dueDay,
          nextDueDate: nextDueDate,
          reminderDaysBefore: reminderDaysBefore,
          isActive: isActive,
        );
      }

      final updatedList = await _repository.fetchSubscriptions();
      state = state.copyWith(
        subscriptions: updatedList,
        isSubmitting: false,
        infoMessage: editingId == null
            ? 'Langganan "$serviceName" ditambahkan.'
            : 'Langganan "$serviceName" diperbarui.',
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

  Future<bool> deleteSubscription(int id) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );
    try {
      await _repository.deleteSubscription(id);
      final updatedList = await _repository.fetchSubscriptions();
      state = state.copyWith(
        subscriptions: updatedList,
        isSubmitting: false,
        infoMessage: 'Langganan dihapus.',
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

  /// Membayar langganan via RPC atomik `pay_subscription` (`UC-34`),
  /// lalu menyinkronkan transaksi pengeluaran (`source = 'subscription'`) & saldo akun.
  Future<PaySubscriptionResult?> paySubscription({
    required Subscription subscription,
    int? accountId,
    DateTime? paidAt,
  }) async {
    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearInfo: true,
    );

    try {
      final result = await _repository.paySubscription(
        subscriptionId: subscription.id,
        accountId: accountId,
        paidAt: paidAt,
      );

      final updatedList = await _repository.fetchSubscriptions();
      await Future.wait([
        ref.read(transactionsControllerProvider.notifier).refresh(),
        ref.read(accountsControllerProvider.notifier).refresh(),
      ]);

      state = state.copyWith(
        subscriptions: updatedList,
        isSubmitting: false,
        infoMessage:
            'Pembayaran "${subscription.serviceName}" (${CurrencyFormatter.formatIdr(subscription.amount)}) dicatat. Jatuh tempo berikutnya: ${DateFormatter.formatShort(result.subscription.nextDueDate)}.',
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
}

final subscriptionsControllerProvider =
    NotifierProvider<SubscriptionsController, SubscriptionsState>(
  SubscriptionsController.new,
);

/// Daftar langganan aktif yang masuk jendela H-3 atau melewati jatuh tempo.
final dueSubscriptionsAlertsProvider =
    Provider<List<EvaluatedSubscription>>((ref) {
  return ref.watch(
    subscriptionsControllerProvider.select((s) => s.summary.alertEvaluations),
  );
});
