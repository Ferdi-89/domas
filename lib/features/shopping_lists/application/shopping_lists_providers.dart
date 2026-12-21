import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/providers/firebase_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../accounts/application/accounts_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../transactions/application/transactions_providers.dart';
import '../data/firestore_shopping_lists_repository.dart';
import '../domain/shopping_list.dart';
import '../domain/shopping_lists_repository.dart';

class ShoppingListsState {
  const ShoppingListsState({
    this.lists = const <ShoppingList>[],
    this.items = const <ShoppingItem>[],
    this.selectedListId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.purchaseToastMessage,
  });

  final List<ShoppingList> lists;
  final List<ShoppingItem> items;
  final int? selectedListId;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? purchaseToastMessage;

  ShoppingList? get activeList {
    if (lists.isEmpty) return null;
    if (selectedListId != null) {
      final found = lists.where((l) => l.id == selectedListId).firstOrNull;
      if (found != null) return found;
    }
    return lists.first;
  }

  List<ShoppingItem> get activeItems {
    final current = activeList;
    if (current == null) return const <ShoppingItem>[];
    return items
        .where((item) => item.shoppingListId == current.id)
        .toList(growable: false);
  }

  ShoppingSummary get activeSummary =>
      ShoppingListCalculator.summarize(activeItems);

  ShoppingListsState copyWith({
    List<ShoppingList>? lists,
    List<ShoppingItem>? items,
    int? selectedListId,
    bool clearSelectedList = false,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    String? purchaseToastMessage,
    bool clearToast = false,
  }) {
    return ShoppingListsState(
      lists: lists ?? this.lists,
      items: items ?? this.items,
      selectedListId: clearSelectedList
          ? null
          : (selectedListId ?? this.selectedListId),
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      purchaseToastMessage: clearToast
          ? null
          : (purchaseToastMessage ?? this.purchaseToastMessage),
    );
  }
}

final shoppingListsRepositoryProvider = Provider<ShoppingListsRepository>((
  ref,
) {
  final firestore = ref.watch(firestoreProvider);
  final auth = ref.watch(firebaseAuthProvider);
  if (firestore == null || auth == null) {
    return const UnconfiguredShoppingListsRepository();
  }
  return FirestoreShoppingListsRepository(firestore, auth);
});

class ShoppingListsController extends Notifier<ShoppingListsState> {
  ShoppingListsRepository get _repository =>
      ref.read(shoppingListsRepositoryProvider);

  @override
  ShoppingListsState build() {
    final user = ref.watch(authControllerProvider.select((s) => s.user));
    ref.watch(shoppingListsRepositoryProvider);

    if (user == null) {
      return const ShoppingListsState();
    }

    Future<void>.microtask(refresh);
    return const ShoppingListsState(isLoading: true);
  }

  void selectList(int listId) {
    state = state.copyWith(selectedListId: listId);
  }

  void dismissToast() {
    if (state.purchaseToastMessage != null) {
      state = state.copyWith(clearToast: true);
    }
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final results = await Future.wait([
        _repository.fetchLists(),
        _repository.fetchAllItems(),
      ]);
      final lists = results[0] as List<ShoppingList>;
      final items = results[1] as List<ShoppingItem>;
      state = state.copyWith(
        lists: lists,
        items: items,
        selectedListId: state.selectedListId ?? lists.firstOrNull?.id,
        isLoading: false,
      );
    } catch (error) {
      final failure = FailureMapper.fromException(error);
      state = state.copyWith(isLoading: false, errorMessage: failure.message);
    }
  }

  Future<bool> saveList({
    int? editingId,
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    if (title.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Judul daftar belanja wajib diisi.');
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final ShoppingList saved;
      if (editingId == null) {
        saved = await _repository.createList(
          title: title,
          categoryId: categoryId,
          accountId: accountId,
          budgetId: budgetId,
        );
      } else {
        saved = await _repository.updateList(
          id: editingId,
          title: title,
          categoryId: categoryId,
          accountId: accountId,
          budgetId: budgetId,
        );
      }
      final lists = await _repository.fetchLists();
      state = state.copyWith(
        lists: lists,
        selectedListId: saved.id,
        isSubmitting: false,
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

  Future<bool> deleteList(int id) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await _repository.deleteList(id);
      final results = await Future.wait([
        _repository.fetchLists(),
        _repository.fetchAllItems(),
      ]);
      final lists = results[0] as List<ShoppingList>;
      state = state.copyWith(
        lists: lists,
        items: results[1] as List<ShoppingItem>,
        selectedListId: lists.firstOrNull?.id,
        clearSelectedList: lists.isEmpty,
        isSubmitting: false,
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

  Future<bool> addItem({
    required int shoppingListId,
    required String name,
    required double estimatedPrice,
  }) async {
    if (name.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Nama item belanja wajib diisi.');
      return false;
    }
    if (estimatedPrice < 0) {
      state = state.copyWith(errorMessage: 'Harga estimasi harus >= 0.');
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await _repository.addItem(
        shoppingListId: shoppingListId,
        name: name,
        estimatedPrice: estimatedPrice,
      );
      final items = await _repository.fetchAllItems();
      state = state.copyWith(items: items, isSubmitting: false);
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

  Future<bool> updateItem({
    required int itemId,
    required String name,
    required double estimatedPrice,
  }) async {
    if (name.trim().isEmpty) {
      state = state.copyWith(errorMessage: 'Nama item belanja wajib diisi.');
      return false;
    }
    if (estimatedPrice < 0) {
      state = state.copyWith(errorMessage: 'Harga estimasi harus >= 0.');
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await _repository.updateItem(
        id: itemId,
        name: name,
        estimatedPrice: estimatedPrice,
      );
      final items = await _repository.fetchAllItems();
      state = state.copyWith(items: items, isSubmitting: false);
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

  Future<bool> deleteItem(int itemId) async {
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await _repository.deleteItem(itemId);
      final items = await _repository.fetchAllItems();
      state = state.copyWith(items: items, isSubmitting: false);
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

  /// Menandai item sudah dibeli via RPC atomik `mark_shopping_item_purchased`,
  /// menyinkronkan daftar transaksi, budget kategori, dan saldo akun (`UC-19`, `UC-20`).
  Future<PurchaseItemResult?> markPurchased({
    required ShoppingItem item,
    double? actualPrice,
    int? accountId,
    int? budgetId,
    bool overrideAccount = false,
    bool overrideBudget = false,
    String? categoryName,
    String? budgetName,
  }) async {
    if (item.isPurchased) {
      return PurchaseItemResult(alreadyPurchased: true, item: item);
    }

    final effectivePrice = actualPrice ?? item.estimatedPrice;
    if (effectivePrice <= 0) {
      state = state.copyWith(
        errorMessage: 'Harga beli aktual harus lebih dari Rp 0.',
      );
      return null;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      clearToast: true,
    );

    try {
      final result = await _repository.markItemPurchased(
        itemId: item.id,
        actualPrice: effectivePrice,
        accountId: accountId,
        budgetId: budgetId,
        overrideAccount: overrideAccount,
        overrideBudget: overrideBudget,
      );

      final items = await _repository.fetchAllItems();

      if (!result.alreadyPurchased) {
        await Future.wait([
          ref.read(transactionsControllerProvider.notifier).refresh(),
          ref.read(accountsControllerProvider.notifier).refresh(),
        ]);
      }

      final linkedBudgetId = result.transaction?.budgetId;
      final targetLabel = budgetName ?? categoryName ?? 'kategori terkait';
      state = state.copyWith(
        items: items,
        isSubmitting: false,
        purchaseToastMessage: result.alreadyPurchased
            ? '${item.name} sudah tercatat sebelumnya (idempoten).'
            : linkedBudgetId != null
            ? '${item.name} dicatat sebagai pengeluaran & memotong anggaran $targetLabel (${CurrencyFormatter.formatIdr(-result.item.effectivePrice)}).'
            : '${item.name} dicatat sebagai pengeluaran (${CurrencyFormatter.formatIdr(-result.item.effectivePrice)}).',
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

final shoppingListsControllerProvider =
    NotifierProvider<ShoppingListsController, ShoppingListsState>(
      ShoppingListsController.new,
    );
