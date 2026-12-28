import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:domas/core/errors/app_failure.dart';
import 'package:domas/core/providers/period_provider.dart';
import 'package:domas/features/accounts/application/accounts_providers.dart';
import 'package:domas/features/accounts/domain/accounts_repository.dart';
import 'package:domas/features/accounts/domain/cash_account.dart';
import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:domas/features/auth/domain/user_profile.dart';
import 'package:domas/features/budgets/domain/budget.dart';
import 'package:domas/features/budgets/domain/budgets_repository.dart';
import 'package:domas/features/shopping_lists/domain/shopping_list.dart';
import 'package:domas/features/shopping_lists/domain/shopping_lists_repository.dart';
import 'package:domas/features/split_bills/domain/bill_calculation_service.dart';
import 'package:domas/features/split_bills/domain/guest_bill.dart';
import 'package:domas/features/split_bills/domain/guest_bill_repository.dart';
import 'package:domas/features/split_bills/domain/split_bill.dart';
import 'package:domas/features/split_bills/domain/split_bills_repository.dart';
import 'package:domas/features/subscriptions/domain/subscription.dart';
import 'package:domas/features/subscriptions/domain/subscriptions_repository.dart';
import 'package:domas/features/transactions/application/transactions_providers.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';
import 'package:domas/features/transactions/domain/transactions_repository.dart';

import '../../auth/application/auth_controller_test.dart';

class InMemoryLedgerStore {
  InMemoryLedgerStore() {
    accounts = [
      const CashAccount(
        id: 1,
        userId: 'u1',
        name: 'BCA Kas',
        type: AccountType.bank,
        accountNumber: '8820-4910',
        balance: 1000000,
        minimumThreshold: 200000,
      ),
      const CashAccount(
        id: 2,
        userId: 'u1',
        name: 'GoPay',
        type: AccountType.eWallet,
        balance: 250000,
      ),
    ];
    categories = [
      const TransactionCategory(
        id: 1,
        name: 'Makan & Minum',
        type: TransactionType.expense,
      ),
      const TransactionCategory(
        id: 2,
        name: 'Transportasi',
        type: TransactionType.expense,
      ),
      const TransactionCategory(
        id: 3,
        name: 'Uang Saku / Ortu',
        type: TransactionType.income,
      ),
    ];
    transactions = [];
    transfers = [];
    budgets = [];
    shoppingLists = [];
    shoppingItems = [];
    splitBills = [];
    subscriptions = [];
  }

  late List<CashAccount> accounts;
  late List<TransactionCategory> categories;
  late List<LedgerTransaction> transactions;
  late List<AccountTransfer> transfers;
  late List<Budget> budgets;
  late List<ShoppingList> shoppingLists;
  late List<ShoppingItem> shoppingItems;
  late List<SplitBillBundle> splitBills;
  late List<Subscription> subscriptions;
  int _nextAccId = 3;
  int _nextCatId = 4;
  int _nextTxId = 1;
  int _nextTransferId = 1;
  int _nextBudgetId = 1;
  int _nextListId = 1;
  int _nextItemId = 1;
  int _nextSplitSeq = 1;
  int _nextSubId = 1;
}

class FakeBudgetsRepository implements BudgetsRepository {
  FakeBudgetsRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<List<Budget>> fetchBudgets({
    required int year,
    required int month,
  }) async {
    return store.budgets
        .where((b) => b.year == year && b.month == month)
        .toList(growable: false);
  }

  @override
  Future<Budget> createBudget({
    required String name,
    int? categoryId,
    required double limitAmount,
    required int month,
    required int year,
  }) async {
    final created = Budget(
      id: store._nextBudgetId++,
      userId: 'u1',
      name: name.trim(),
      categoryId: categoryId,
      limitAmount: limitAmount,
      month: month,
      year: year,
    );
    store.budgets.add(created);
    return created;
  }

  @override
  Future<Budget> updateBudget({
    required int id,
    required String name,
    int? categoryId,
    required double limitAmount,
  }) async {
    final idx = store.budgets.indexWhere((b) => b.id == id);
    if (idx == -1) throw const NotFoundFailure();
    final updated = store.budgets[idx].copyWith(
      name: name.trim(),
      categoryId: categoryId,
      clearCategoryId: categoryId == null,
      limitAmount: limitAmount,
    );
    store.budgets[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteBudget(int id) async {
    store.budgets.removeWhere((b) => b.id == id);
    for (var i = 0; i < store.transactions.length; i++) {
      if (store.transactions[i].budgetId == id) {
        store.transactions[i] =
            store.transactions[i].copyWith(clearBudgetId: true);
      }
    }
    for (var i = 0; i < store.shoppingLists.length; i++) {
      if (store.shoppingLists[i].budgetId == id) {
        store.shoppingLists[i] =
            store.shoppingLists[i].copyWith(clearBudgetId: true);
      }
    }
  }
}

class FakeAccountsRepository implements AccountsRepository {
  FakeAccountsRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<List<CashAccount>> fetchAccounts() async =>
      List<CashAccount>.from(store.accounts);

  @override
  Future<List<AccountTransfer>> fetchTransfers({int limit = 25}) async =>
      List<AccountTransfer>.from(store.transfers.take(limit));

  @override
  Future<CashAccount> createAccount({
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    final created = CashAccount(
      id: _nextId(),
      userId: 'u1',
      name: name.trim(),
      type: type,
      accountNumber: accountNumber,
      balance: balance,
      minimumThreshold: minimumThreshold,
      isActive: isActive,
    );
    store.accounts.add(created);
    return created;
  }

  int _nextId() => store._nextAccId++;

  @override
  Future<CashAccount> updateAccount({
    required int id,
    required String name,
    required AccountType type,
    String? accountNumber,
    required double balance,
    double minimumThreshold = 0,
    bool isActive = true,
  }) async {
    final idx = store.accounts.indexWhere((a) => a.id == id);
    if (idx == -1) throw const NotFoundFailure();
    final updated = store.accounts[idx].copyWith(
      name: name.trim(),
      type: type,
      accountNumber: accountNumber,
      balance: balance,
      minimumThreshold: minimumThreshold,
      isActive: isActive,
    );
    store.accounts[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteAccount(int id) async {
    store.accounts.removeWhere((a) => a.id == id);
  }

  @override
  Future<AccountTransfer> transferBetweenAccounts({
    required int fromAccountId,
    required int toAccountId,
    required double amount,
    String? note,
  }) async {
    final fromIdx = store.accounts.indexWhere((a) => a.id == fromAccountId);
    final toIdx = store.accounts.indexWhere((a) => a.id == toAccountId);
    if (fromIdx == -1 || toIdx == -1) throw const NotFoundFailure();
    if (store.accounts[fromIdx].balance < amount) {
      throw const ValidationFailure('Saldo tidak mencukupi.');
    }

    store.accounts[fromIdx] = store.accounts[fromIdx].copyWith(
      balance: store.accounts[fromIdx].balance - amount,
    );
    store.accounts[toIdx] = store.accounts[toIdx].copyWith(
      balance: store.accounts[toIdx].balance + amount,
    );

    final transfer = AccountTransfer(
      id: store._nextTransferId++,
      userId: 'u1',
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      amount: amount,
      note: note,
      transferredAt: DateTime.now(),
    );
    store.transfers.insert(0, transfer);
    return transfer;
  }
}

class FakeTransactionsRepository implements TransactionsRepository {
  FakeTransactionsRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<List<TransactionCategory>> fetchCategories() async =>
      List<TransactionCategory>.from(store.categories);

  @override
  Future<TransactionCategory> createCustomCategory({
    required String name,
    required TransactionType type,
    String? icon,
    String? color,
  }) async {
    final created = TransactionCategory(
      id: store._nextCatId++,
      userId: 'u1',
      name: name.trim(),
      type: type,
      icon: icon,
      color: color,
    );
    store.categories.add(created);
    return created;
  }

  @override
  Future<TransactionCategory> updateCustomCategory({
    required int id,
    required String name,
    String? icon,
    String? color,
  }) async {
    final idx = store.categories.indexWhere((c) => c.id == id);
    if (idx == -1) throw const NotFoundFailure();
    final current = store.categories[idx];
    final updated = TransactionCategory(
      id: current.id,
      userId: current.userId,
      name: name.trim(),
      type: current.type,
      icon: icon ?? current.icon,
      color: color ?? current.color,
    );
    store.categories[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteCustomCategory(int id) async {
    store.categories.removeWhere((c) => c.id == id && c.userId != null);
  }

  @override
  Future<List<LedgerTransaction>> fetchTransactions({
    required int year,
    required int month,
  }) async {
    return store.transactions
        .where((t) =>
            t.transactionDate.year == year && t.transactionDate.month == month)
        .toList(growable: false);
  }

  void _applyAccountDelta(int? accountId, double delta) {
    if (accountId == null) return;
    final idx = store.accounts.indexWhere((a) => a.id == accountId);
    if (idx == -1) throw const NotFoundFailure();
    final next = store.accounts[idx].balance + delta;
    if (next < 0) throw const ValidationFailure('Saldo akun tidak mencukupi.');
    store.accounts[idx] = store.accounts[idx].copyWith(balance: next);
  }

  @override
  Future<LedgerTransaction> recordTransaction({
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
    TransactionSource source = TransactionSource.manual,
    String? referenceId,
  }) async {
    final delta = type == TransactionType.income ? amount : -amount;
    _applyAccountDelta(accountId, delta);

    final created = LedgerTransaction(
      id: store._nextTxId++,
      userId: 'u1',
      categoryId: categoryId,
      accountId: accountId,
      budgetId: type == TransactionType.expense ? budgetId : null,
      type: type,
      amount: amount,
      transactionDate: transactionDate,
      description: description,
      source: source,
      referenceId: referenceId,
    );
    store.transactions.insert(0, created);
    return created;
  }

  @override
  Future<bool> transactionExistsWithReference({
    required TransactionSource source,
    required String referenceId,
  }) async {
    return store.transactions.any(
      (t) => t.source == source && t.referenceId == referenceId,
    );
  }

  @override
  Future<LedgerTransaction> updateTransaction({
    required int transactionId,
    required int categoryId,
    required TransactionType type,
    required double amount,
    required DateTime transactionDate,
    String? description,
    int? accountId,
    int? budgetId,
  }) async {
    final idx = store.transactions.indexWhere((t) => t.id == transactionId);
    if (idx == -1) throw const NotFoundFailure();
    final old = store.transactions[idx];

    final oldReverse =
        old.type == TransactionType.income ? -old.amount : old.amount;
    _applyAccountDelta(old.accountId, oldReverse);

    final newApply = type == TransactionType.income ? amount : -amount;
    _applyAccountDelta(accountId, newApply);

    final updated = LedgerTransaction(
      id: old.id,
      userId: old.userId,
      categoryId: categoryId,
      accountId: accountId,
      budgetId: type == TransactionType.expense ? budgetId : null,
      type: type,
      amount: amount,
      transactionDate: transactionDate,
      description: description,
      source: old.source,
      referenceId: old.referenceId,
    );
    store.transactions[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteTransaction(int transactionId) async {
    final idx = store.transactions.indexWhere((t) => t.id == transactionId);
    if (idx == -1) throw const NotFoundFailure();
    final old = store.transactions[idx];
    final reverse = old.type == TransactionType.income ? -old.amount : old.amount;
    _applyAccountDelta(old.accountId, reverse);
    store.transactions.removeAt(idx);
  }
}

class FakeShoppingListsRepository implements ShoppingListsRepository {
  FakeShoppingListsRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<List<ShoppingList>> fetchLists() async =>
      List<ShoppingList>.from(store.shoppingLists);

  @override
  Future<List<ShoppingItem>> fetchAllItems() async =>
      List<ShoppingItem>.from(store.shoppingItems);

  @override
  Future<ShoppingList> createList({
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    final created = ShoppingList(
      id: store._nextListId++,
      userId: 'u1',
      categoryId: categoryId,
      accountId: accountId,
      budgetId: budgetId,
      title: title.trim(),
    );
    store.shoppingLists.insert(0, created);
    return created;
  }

  @override
  Future<ShoppingList> updateList({
    required int id,
    required String title,
    required int categoryId,
    int? accountId,
    int? budgetId,
  }) async {
    final idx = store.shoppingLists.indexWhere((l) => l.id == id);
    if (idx == -1) throw const NotFoundFailure();
    final updated = store.shoppingLists[idx].copyWith(
      title: title.trim(),
      categoryId: categoryId,
      accountId: accountId,
      clearAccountId: accountId == null,
      budgetId: budgetId,
      clearBudgetId: budgetId == null,
    );
    store.shoppingLists[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteList(int id) async {
    store.shoppingLists.removeWhere((l) => l.id == id);
    store.shoppingItems.removeWhere((i) => i.shoppingListId == id);
  }

  @override
  Future<ShoppingItem> addItem({
    required int shoppingListId,
    required String name,
    required double estimatedPrice,
  }) async {
    final created = ShoppingItem(
      id: store._nextItemId++,
      shoppingListId: shoppingListId,
      name: name.trim(),
      estimatedPrice: estimatedPrice,
    );
    store.shoppingItems.add(created);
    return created;
  }

  @override
  Future<ShoppingItem> updateItem({
    required int id,
    required String name,
    required double estimatedPrice,
  }) async {
    final idx = store.shoppingItems.indexWhere((i) => i.id == id);
    if (idx == -1) throw const NotFoundFailure();
    final updated = store.shoppingItems[idx].copyWith(
      name: name.trim(),
      estimatedPrice: estimatedPrice,
    );
    store.shoppingItems[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteItem(int id) async {
    store.shoppingItems.removeWhere((i) => i.id == id);
  }

  @override
  Future<PurchaseItemResult> markItemPurchased({
    required int itemId,
    double? actualPrice,
    int? accountId,
    int? budgetId,
    bool overrideAccount = false,
    bool overrideBudget = false,
  }) async {
    final idx = store.shoppingItems.indexWhere((i) => i.id == itemId);
    if (idx == -1) throw const NotFoundFailure();
    final item = store.shoppingItems[idx];

    if (item.isPurchased) {
      return PurchaseItemResult(
        alreadyPurchased: true,
        item: item,
      );
    }

    final list = store.shoppingLists.firstWhere(
      (l) => l.id == item.shoppingListId,
      orElse: () => throw const NotFoundFailure(),
    );

    final effectivePrice = actualPrice ?? item.estimatedPrice;
    if (effectivePrice <= 0) {
      throw const ValidationFailure('Harga aktual harus lebih besar dari 0.');
    }

    final effectiveAccountId =
        overrideAccount ? accountId : (accountId ?? list.accountId);
    double? updatedBalance;
    if (effectiveAccountId != null) {
      final accIdx =
          store.accounts.indexWhere((a) => a.id == effectiveAccountId);
      if (accIdx == -1) throw const NotFoundFailure();
      final nextBalance = store.accounts[accIdx].balance - effectivePrice;
      if (nextBalance < 0) {
        throw const ValidationFailure('Saldo akun tidak mencukupi.');
      }
      store.accounts[accIdx] =
          store.accounts[accIdx].copyWith(balance: nextBalance);
      updatedBalance = nextBalance;
    }

    final now = DateTime.now();
    final updatedItem = item.copyWith(
      actualPrice: effectivePrice,
      isPurchased: true,
      purchasedAt: now,
    );
    store.shoppingItems[idx] = updatedItem;

    final effectiveBudgetId =
        overrideBudget ? budgetId : (budgetId ?? list.budgetId);
    final tx = LedgerTransaction(
      id: store._nextTxId++,
      userId: 'u1',
      categoryId: list.categoryId,
      accountId: effectiveAccountId,
      budgetId: effectiveBudgetId,
      type: TransactionType.expense,
      amount: effectivePrice,
      transactionDate: now,
      description: 'Belanja: ${item.name}',
      source: TransactionSource.shoppingList,
      referenceId: '${item.id}',
      createdAt: now,
    );
    store.transactions.insert(0, tx);

    return PurchaseItemResult(
      alreadyPurchased: false,
      item: updatedItem,
      transaction: tx,
      accountBalance: updatedBalance,
    );
  }
}

class FakeSplitBillsRepository implements SplitBillsRepository {
  FakeSplitBillsRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<List<SplitBillBundle>> fetchSplitBills() async =>
      List<SplitBillBundle>.from(store.splitBills);

  @override
  Future<SplitBillBundle> createSplitBill(CreateSplitBillInput input) async {
    final calc = BillCalculationService.calculate(
      members: input.members,
      items: input.items,
      taxAmount: input.taxAmount,
      discountAmount: input.discountAmount,
    );
    final seq = store._nextSplitSeq++;
    final billId = '00000000-0000-4000-8000-${seq.toString().padLeft(12, '0')}';
    final guestToken =
        '11111111-1111-4000-8000-${seq.toString().padLeft(12, '0')}';
    final now = DateTime.now();

    final bill = SplitBill(
      id: billId,
      userId: 'u1',
      title: input.title.trim(),
      totalAmount: calc.totalAmount,
      taxAmount: calc.taxAmount,
      discountAmount: calc.discountAmount,
      guestToken: guestToken,
      status: SplitBillStatus.active,
      accountId: input.accountId,
      paymentInfo: input.paymentInfo,
      createdAt: now,
    );

    final memberIdByKey = <String, int>{};
    final members = <SplitBillMember>[];
    for (final m in input.members) {
      final id = store._nextSplitSeq++;
      memberIdByKey[m.key] = id;
      members.add(
        SplitBillMember(
          id: id,
          splitBillId: billId,
          name: m.name.trim(),
          phoneNumber:
              WhatsAppBillingHelper.normalizeIndonesianPhone(m.phoneNumber) ??
                  m.phoneNumber,
          amountOwed: calc.memberShares[m.key]?.amountOwed ?? 0,
          isPaid: m.isOwner,
          paidAt: m.isOwner ? now : null,
        ),
      );
    }

    final items = <SplitBillItem>[];
    final assignments = <SplitBillItemAssignment>[];
    for (final itemInput in input.items) {
      final itemId = store._nextSplitSeq++;
      items.add(
        SplitBillItem(
          id: itemId,
          splitBillId: billId,
          name: itemInput.name.trim(),
          price: itemInput.unitPrice,
          quantity: itemInput.quantity,
        ),
      );
      final ratios = calc.normalizedItemRatios[itemInput.key] ?? const {};
      for (final entry in ratios.entries) {
        final memberId = memberIdByKey[entry.key];
        if (memberId != null) {
          assignments.add(
            SplitBillItemAssignment(
              id: store._nextSplitSeq++,
              splitBillItemId: itemId,
              splitBillMemberId: memberId,
              splitRatio: entry.value,
            ),
          );
        }
      }
    }

    final bundle = SplitBillBundle(
      bill: bill,
      members: members,
      items: items,
      assignments: assignments,
    );
    store.splitBills.insert(0, bundle);
    return bundle;
  }

  @override
  Future<void> toggleMemberPaid({
    required int memberId,
    required bool isPaid,
  }) async {
    final now = DateTime.now();
    for (var i = 0; i < store.splitBills.length; i++) {
      final b = store.splitBills[i];
      final mIdx = b.members.indexWhere((m) => m.id == memberId);
      if (mIdx != -1) {
        final updatedMembers = List<SplitBillMember>.from(b.members);
        updatedMembers[mIdx] = updatedMembers[mIdx].copyWith(
          isPaid: isPaid,
          paidAt: isPaid ? now : null,
          clearPaidAt: !isPaid,
        );
        store.splitBills[i] = b.copyWith(members: updatedMembers);
        return;
      }
    }
    throw const NotFoundFailure();
  }

  @override
  Future<CompleteSplitBillResult> completeSplitBill({
    required String splitBillId,
    int? categoryId,
    int? accountId,
  }) async {
    final idx = store.splitBills.indexWhere((b) => b.bill.id == splitBillId);
    if (idx == -1) throw const NotFoundFailure();
    final bundle = store.splitBills[idx];

    if (bundle.bill.status == SplitBillStatus.settled) {
      return CompleteSplitBillResult(
        alreadySettled: true,
        bill: bundle.bill,
      );
    }

    final now = DateTime.now();
    final settledMembers = bundle.members
        .map(
          (m) => m.isPaid ? m : m.copyWith(isPaid: true, paidAt: now),
        )
        .toList(growable: false);

    final settledBill = bundle.bill.copyWith(
      status: SplitBillStatus.settled,
      settledAt: now,
    );
    store.splitBills[idx] = bundle.copyWith(
      bill: settledBill,
      members: settledMembers,
    );

    final incomeAmount = bundle.bill.totalAmount;
    final effectiveAccountId = accountId ?? bundle.bill.accountId;
    double? newBalance;
    if (effectiveAccountId != null && incomeAmount > 0) {
      final accIdx =
          store.accounts.indexWhere((a) => a.id == effectiveAccountId);
      if (accIdx != -1) {
        newBalance = store.accounts[accIdx].balance + incomeAmount;
        store.accounts[accIdx] =
            store.accounts[accIdx].copyWith(balance: newBalance);
      }
    }

    final tx = LedgerTransaction(
      id: store._nextTxId++,
      userId: 'u1',
      categoryId: categoryId ?? 3,
      accountId: effectiveAccountId,
      type: TransactionType.income,
      amount: incomeAmount > 0 ? incomeAmount : 1,
      transactionDate: now,
      description: 'Pelunasan Split Bill: ${bundle.bill.title}',
      source: TransactionSource.splitBill,
      referenceId: splitBillId,
      createdAt: now,
    );
    store.transactions.insert(0, tx);

    return CompleteSplitBillResult(
      alreadySettled: false,
      bill: settledBill,
      transaction: tx,
      accountBalance: newBalance,
    );
  }

  @override
  Future<void> deleteSplitBill(String splitBillId) async {
    store.splitBills.removeWhere((b) => b.bill.id == splitBillId);
  }
}

class FakeGuestBillRepository implements GuestBillRepository {
  FakeGuestBillRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<GuestSplitBill?> fetchGuestBill(String guestToken) async {
    final normalized = guestToken.trim();
    if (!GuestSplitBill.isValidUuid(normalized)) {
      return null;
    }

    final bundle = store.splitBills
        .where((b) => b.bill.guestToken == normalized)
        .firstOrNull;
    if (bundle == null) return null;

    final acc = bundle.bill.accountId != null
        ? store.accounts
            .where((a) => a.id == bundle.bill.accountId)
            .firstOrNull
        : null;

    return GuestSplitBill(
      id: bundle.bill.id,
      title: bundle.bill.title,
      organizerName: 'Raka Pratama',
      totalAmount: bundle.bill.totalAmount,
      taxAmount: bundle.bill.taxAmount,
      discountAmount: bundle.bill.discountAmount,
      status: bundle.bill.status,
      paymentInfo: bundle.bill.paymentInfo,
      accountName: acc?.name,
      accountNumber: acc?.accountNumber,
      createdAt: bundle.bill.createdAt,
      settledAt: bundle.bill.settledAt,
      members: bundle.members
          .map(
            (m) => GuestBillMember(
              id: m.id,
              name: m.name,
              amountOwed: m.amountOwed,
              isPaid: m.isPaid,
              paidAt: m.paidAt,
            ),
          )
          .toList(growable: false),
      items: bundle.items
          .map(
            (i) => GuestBillItem(
              id: i.id,
              name: i.name,
              price: i.price,
              quantity: i.quantity,
            ),
          )
          .toList(growable: false),
    );
  }
}

class FakeSubscriptionsRepository implements SubscriptionsRepository {
  FakeSubscriptionsRepository(this.store);

  final InMemoryLedgerStore store;

  @override
  Future<List<Subscription>> fetchSubscriptions() async =>
      List<Subscription>.from(store.subscriptions);

  @override
  Future<Subscription> createSubscription({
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
    final created = Subscription(
      id: store._nextSubId++,
      userId: 'u1',
      categoryId: categoryId,
      accountId: accountId,
      serviceName: serviceName.trim(),
      amount: amount,
      billingCycle: billingCycle,
      dueDay: dueDay.clamp(1, 31),
      nextDueDate: SubscriptionStatusEvaluator.dateOnly(nextDueDate),
      reminderDaysBefore: reminderDaysBefore,
      isActive: isActive,
    );
    store.subscriptions.add(created);
    return created;
  }

  @override
  Future<Subscription> updateSubscription({
    required int id,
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
    final idx = store.subscriptions.indexWhere((s) => s.id == id);
    if (idx == -1) throw const NotFoundFailure();
    final updated = store.subscriptions[idx].copyWith(
      categoryId: categoryId,
      accountId: accountId,
      clearAccountId: accountId == null,
      serviceName: serviceName.trim(),
      amount: amount,
      billingCycle: billingCycle,
      dueDay: dueDay.clamp(1, 31),
      nextDueDate: SubscriptionStatusEvaluator.dateOnly(nextDueDate),
      reminderDaysBefore: reminderDaysBefore,
      isActive: isActive,
    );
    store.subscriptions[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteSubscription(int id) async {
    store.subscriptions.removeWhere((s) => s.id == id);
  }

  @override
  Future<PaySubscriptionResult> paySubscription({
    required int subscriptionId,
    int? accountId,
    DateTime? paidAt,
  }) async {
    final idx = store.subscriptions.indexWhere((s) => s.id == subscriptionId);
    if (idx == -1) throw const NotFoundFailure();
    final sub = store.subscriptions[idx];
    final effectiveAccountId = accountId ?? sub.accountId;

    double? updatedBalance;
    if (effectiveAccountId != null) {
      final accIdx =
          store.accounts.indexWhere((a) => a.id == effectiveAccountId);
      if (accIdx == -1) throw const NotFoundFailure();
      final nextBalance = store.accounts[accIdx].balance - sub.amount;
      if (nextBalance < 0) {
        throw const ValidationFailure('Saldo akun tidak mencukupi.');
      }
      store.accounts[accIdx] =
          store.accounts[accIdx].copyWith(balance: nextBalance);
      updatedBalance = nextBalance;
    }

    final paymentTime = paidAt ?? DateTime.now();
    final nextDue = SubscriptionStatusEvaluator.advanceNextDueDate(
      currentDueDate: sub.nextDueDate,
      cycle: sub.billingCycle,
      dueDay: sub.dueDay,
    );

    final updatedSub = sub.copyWith(
      nextDueDate: nextDue,
      lastPaidAt: paymentTime,
    );
    store.subscriptions[idx] = updatedSub;

    final tx = LedgerTransaction(
      id: store._nextTxId++,
      userId: 'u1',
      categoryId: sub.categoryId,
      accountId: effectiveAccountId,
      type: TransactionType.expense,
      amount: sub.amount,
      transactionDate: paymentTime,
      description: 'Langganan: ${sub.serviceName}',
      source: TransactionSource.subscription,
      referenceId: '${sub.id}',
      createdAt: paymentTime,
    );
    store.transactions.insert(0, tx);

    return PaySubscriptionResult(
      subscription: updatedSub,
      transaction: tx,
      accountBalance: updatedBalance,
    );
  }
}

void main() {
  group('Accounts & Transactions Integration Controllers', () {
    test(
        'transfer, record, update, and delete keep account balances & liquidity consistent',
        () async {
      final store = InMemoryLedgerStore();
      final authRepo = FakeAuthRepository(
        initialUser: const UserProfile(
          id: 'u1',
          name: 'Raka Pratama',
          email: 'raka@kampus.id',
        ),
      );
      addTearDown(authRepo.dispose);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          accountsRepositoryProvider
              .overrideWithValue(FakeAccountsRepository(store)),
          transactionsRepositoryProvider
              .overrideWithValue(FakeTransactionsRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      container.read(ledgerPeriodProvider.notifier).setPeriod(2026, 11);
      await container.read(accountsControllerProvider.notifier).refresh();
      await container.read(transactionsControllerProvider.notifier).refresh();

      expect(
        container.read(accountsControllerProvider).summary.totalLiquidity,
        1250000,
      );

      // 1. Transfer Rp 150.000 from BCA (1.000.000) to GoPay (250.000)
      final transferOk =
          await container.read(accountsControllerProvider.notifier).transfer(
                fromAccountId: 1,
                toAccountId: 2,
                amount: 150000,
                note: 'Top-up',
              );
      expect(transferOk, isTrue);

      var accounts = container.read(accountsControllerProvider).accounts;
      expect(accounts.firstWhere((a) => a.id == 1).balance, 850000);
      expect(accounts.firstWhere((a) => a.id == 2).balance, 400000);
      expect(
        container.read(accountsControllerProvider).summary.totalLiquidity,
        1250000,
      );

      // 2. Record expense Rp 50.000 from GoPay -> balance becomes 350.000
      final recordOk = await container
          .read(transactionsControllerProvider.notifier)
          .saveTransaction(
            categoryId: 1,
            type: TransactionType.expense,
            amount: 50000,
            transactionDate: DateTime(2026, 11, 16),
            description: 'Kopi & Roti',
            accountId: 2,
          );
      expect(recordOk, isTrue);
      expect(
        container
            .read(accountsControllerProvider)
            .accounts
            .firstWhere((a) => a.id == 2)
            .balance,
        350000,
      );

      // 3. Update expense from Rp 50.000 to Rp 80.000 -> GoPay becomes 320.000
      final txId =
          container.read(transactionsControllerProvider).transactions.first.id;
      final updateOk = await container
          .read(transactionsControllerProvider.notifier)
          .saveTransaction(
            editingId: txId,
            categoryId: 1,
            type: TransactionType.expense,
            amount: 80000,
            transactionDate: DateTime(2026, 11, 16),
            description: 'Kopi & Roti Besar',
            accountId: 2,
          );
      expect(updateOk, isTrue);
      expect(
        container
            .read(accountsControllerProvider)
            .accounts
            .firstWhere((a) => a.id == 2)
            .balance,
        320000,
      );

      // 4. Delete expense -> GoPay restored to 400.000
      final deleteOk = await container
          .read(transactionsControllerProvider.notifier)
          .deleteTransaction(txId);
      expect(deleteOk, isTrue);
      expect(
        container
            .read(accountsControllerProvider)
            .accounts
            .firstWhere((a) => a.id == 2)
            .balance,
        400000,
      );
      expect(
        container.read(transactionsControllerProvider).transactions,
        isEmpty,
      );
    });
  });
}
