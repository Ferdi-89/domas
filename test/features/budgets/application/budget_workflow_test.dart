import 'package:domas/app/app.dart';
import 'package:domas/app/router/app_router.dart';
import 'package:domas/core/providers/period_provider.dart';
import 'package:domas/core/utils/formatters.dart';
import 'package:domas/features/accounts/application/accounts_providers.dart';
import 'package:domas/features/accounts/domain/cash_account.dart';
import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:domas/features/auth/domain/user_profile.dart';
import 'package:domas/features/budgets/application/budgets_providers.dart';
import 'package:domas/features/budgets/domain/budget.dart';
import 'package:domas/features/budgets/domain/budget_alert_evaluator.dart';
import 'package:domas/features/shopping_lists/application/shopping_lists_providers.dart';
import 'package:domas/features/split_bills/application/split_bills_providers.dart';
import 'package:domas/features/subscriptions/application/subscriptions_providers.dart';
import 'package:domas/features/transactions/application/transactions_providers.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../accounts/application/accounts_and_transactions_test.dart';
import '../../auth/application/auth_controller_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const sampleUser = UserProfile(
    id: 'u1',
    name: 'Raka Mahendra',
    email: 'raka@kampus.id',
  );

  ProviderContainer createContainer(
    FakeAuthRepository authRepo,
    InMemoryLedgerStore store,
  ) {
    return ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        accountsRepositoryProvider
            .overrideWithValue(FakeAccountsRepository(store)),
        transactionsRepositoryProvider
            .overrideWithValue(FakeTransactionsRepository(store)),
        budgetsRepositoryProvider
            .overrideWithValue(FakeBudgetsRepository(store)),
        shoppingListsRepositoryProvider
            .overrideWithValue(FakeShoppingListsRepository(store)),
        splitBillsRepositoryProvider
            .overrideWithValue(FakeSplitBillsRepository(store)),
        subscriptionsRepositoryProvider
            .overrideWithValue(FakeSubscriptionsRepository(store)),
      ],
    );
  }

  group('Budget Controller & Transaction Linking', () {
    test(
        'budgets calculate strictly from transactions that select them, including edits & unlinking',
        () async {
      final now = DateTime.now();
      final store = InMemoryLedgerStore();
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);

      final container = createContainer(authRepo, store);
      addTearDown(container.dispose);

      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(now.year, now.month);
      await container.read(accountsControllerProvider.notifier).refresh();
      await container.read(transactionsControllerProvider.notifier).refresh();
      await container.read(budgetsControllerProvider.notifier).refresh();

      // Create 2 custom budgets in the same month (one without category, one with category 1)
      expect(
        await container.read(budgetsControllerProvider.notifier).saveBudget(
              name: 'Dana KKN',
              categoryId: null,
              limitAmount: 500000,
            ),
        isTrue,
      );
      expect(
        await container.read(budgetsControllerProvider.notifier).saveBudget(
              name: 'Makan Harian',
              categoryId: 1,
              limitAmount: 300000,
            ),
        isTrue,
      );

      final budgets = container.read(budgetsControllerProvider).budgets;
      expect(budgets.length, 2);
      final kknBudget = budgets.firstWhere((b) => b.name == 'Dana KKN');
      final makanBudget = budgets.firstWhere((b) => b.name == 'Makan Harian');

      // 1. Add expense WITHOUT selecting any budget (category 1)
      expect(
        await container
            .read(transactionsControllerProvider.notifier)
            .saveTransaction(
              categoryId: 1,
              type: TransactionType.expense,
              amount: 100000,
              transactionDate: now,
              description: 'Makan di luar anggaran',
              accountId: 2,
              budgetId: null,
            ),
        isTrue,
      );

      var summary = container.read(budgetsPeriodSummaryProvider);
      expect(summary.totalSpent, 0);

      // 2. Add expense selecting Dana KKN (even with category 2)
      expect(
        await container
            .read(transactionsControllerProvider.notifier)
            .saveTransaction(
              categoryId: 2,
              type: TransactionType.expense,
              amount: 120000,
              transactionDate: now,
              description: 'Bensin survei KKN',
              accountId: 2,
              budgetId: kknBudget.id,
            ),
        isTrue,
      );

      summary = container.read(budgetsPeriodSummaryProvider);
      var kknEval =
          summary.evaluations.firstWhere((e) => e.budget.id == kknBudget.id);
      expect(kknEval.spentAmount, 120000);
      expect(kknEval.remainingAmount, 380000);
      expect(kknEval.transactionCount, 1);

      // 3. Edit that transaction: move from Dana KKN -> Makan Harian
      final kknTx = container
          .read(transactionsControllerProvider)
          .transactions
          .firstWhere((t) => t.budgetId == kknBudget.id);
      expect(
        await container
            .read(transactionsControllerProvider.notifier)
            .saveTransaction(
              editingId: kknTx.id,
              categoryId: 1,
              type: TransactionType.expense,
              amount: 240000,
              transactionDate: now,
              description: 'Konsumsi KKN',
              accountId: 1,
              budgetId: makanBudget.id,
            ),
        isTrue,
      );

      summary = container.read(budgetsPeriodSummaryProvider);
      kknEval =
          summary.evaluations.firstWhere((e) => e.budget.id == kknBudget.id);
      final makanEval =
          summary.evaluations.firstWhere((e) => e.budget.id == makanBudget.id);
      expect(kknEval.spentAmount, 0);
      expect(kknEval.transactionCount, 0);
      expect(makanEval.spentAmount, 240000);
      expect(makanEval.status, BudgetStatus.warning);
      expect(makanEval.transactionCount, 1);

      // 4. Delete transaction -> Makan Harian returns to 0
      expect(
        await container
            .read(transactionsControllerProvider.notifier)
            .deleteTransaction(kknTx.id),
        isTrue,
      );
      summary = container.read(budgetsPeriodSummaryProvider);
      expect(summary.totalSpent, 0);
      expect(
        BudgetAlertEvaluator.transactionsForBudget(
          makanBudget,
          container.read(transactionsControllerProvider).transactions,
        ),
        isEmpty,
      );
    });

    test(
        'deleting a budget clears budgetId from linked transactions, shopping lists, and active transaction budgetFilterId',
        () async {
      final now = DateTime.now();
      final store = InMemoryLedgerStore();
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);

      final container = createContainer(authRepo, store);
      addTearDown(container.dispose);

      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(now.year, now.month);
      await container.read(accountsControllerProvider.notifier).refresh();
      await container.read(transactionsControllerProvider.notifier).refresh();
      await container.read(budgetsControllerProvider.notifier).refresh();
      await container.read(shoppingListsControllerProvider.notifier).refresh();

      expect(
        await container.read(budgetsControllerProvider.notifier).saveBudget(
              name: 'Dana Praktikum',
              categoryId: 1,
              limitAmount: 400000,
            ),
        isTrue,
      );
      final budget = container.read(budgetsControllerProvider).budgets.single;

      expect(
        await container
            .read(transactionsControllerProvider.notifier)
            .saveTransaction(
              categoryId: 1,
              type: TransactionType.expense,
              amount: 75000,
              transactionDate: now,
              description: 'Modul Lab',
              accountId: 1,
              budgetId: budget.id,
            ),
        isTrue,
      );
      expect(
        await container
            .read(shoppingListsControllerProvider.notifier)
            .saveList(
              title: 'Alat Lab',
              categoryId: 1,
              accountId: 1,
              budgetId: budget.id,
            ),
        isTrue,
      );

      container
          .read(transactionsControllerProvider.notifier)
          .setBudgetFilter(budget.id);
      expect(
        container.read(transactionsControllerProvider).budgetFilterId,
        budget.id,
      );

      expect(
        await container
            .read(budgetsControllerProvider.notifier)
            .deleteBudget(budget.id),
        isTrue,
      );

      expect(container.read(budgetsControllerProvider).budgets, isEmpty);
      expect(
        container.read(transactionsControllerProvider).transactions.single.budgetId,
        isNull,
      );
      expect(
        container.read(transactionsControllerProvider).budgetFilterId,
        isNull,
      );
      expect(
        container.read(shoppingListsControllerProvider).lists.single.budgetId,
        isNull,
      );
    });
  });

  group('Budget UI Flow (Desktop & Mobile)', () {
    testWidgets(
        'Create budget, optionally choose budget in TransactionDrawer, and inspect budget detail transactions',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = InMemoryLedgerStore()
        ..accounts.clear()
        ..accounts.add(
          const CashAccount(
            id: 1,
            userId: 'u1',
            name: 'GoPay',
            type: AccountType.eWallet,
            balance: 1000000,
          ),
        );
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);

      final container = createContainer(authRepo, store);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Navigate to Anggaran & create a new budget "Dana Liburan"
      await tester.tap(find.text('Anggaran').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buat Anggaran').first);
      await tester.pumpAndSettle();
      expect(find.text('Buat Anggaran Baru'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Contoh: Makan Harian, Dana KKN, Liburan',
        ),
        'Dana Liburan',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '1000000'),
        '200000',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Buat Anggaran'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dana Liburan'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);

      // 2. Open + Catat drawer, choose "Dana Liburan" optionally, and save Rp 50.000
      await tester.tap(find.text('Catat'));
      await tester.pumpAndSettle();
      expect(find.text('Anggaran (Opsional)'), findsOneWidget);
      expect(find.text('Tanpa anggaran'), findsOneWidget);

      await tester.tap(find.text('+50 rb'));
      await tester.pump();
      await tester.tap(find.text('Dana Liburan').last);
      await tester.pumpAndSettle();

      // Live impact preview should appear for Dana Liburan (25%)
      expect(find.text('Anggaran Dana Liburan'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Contoh: Makan Siang'),
        'Tiket Kereta',
      );
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();

      // Card now shows 25% & 1 trx
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('1 trx'), findsOneWidget);

      // 3. Record another transaction WITHOUT choosing any budget -> budget stays 25%
      await tester.tap(find.text('Catat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+25 rb'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Contoh: Makan Siang'),
        'Jajan Bebas',
      );
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();

      expect(find.text('25%'), findsOneWidget);
      expect(find.text('1 trx'), findsOneWidget);

      // 4. Tap Dana Liburan card -> opens BudgetDetailDrawer with only "Tiket Kereta"
      await tester.tap(find.text('Dana Liburan').first);
      await tester.pumpAndSettle();

      expect(find.text('Terpakai Saat Ini'), findsOneWidget);
      expect(find.text('Transaksi di Anggaran Ini (1)'), findsOneWidget);
      expect(find.text('Tiket Kereta'), findsOneWidget);
      expect(find.text('Jajan Bebas'), findsNothing);
      expect(find.text('Rp 50.000'), findsWidgets);
      expect(find.text('Rp 150.000'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Mobile (375x812) renders BudgetDetailDrawer and optional budget selector without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final store = InMemoryLedgerStore()
        ..budgets.add(
          Budget(
            id: 1,
            userId: 'u1',
            name: 'Kopi & Nongkrong',
            categoryId: 1,
            limitAmount: 100000,
            month: now.month,
            year: now.year,
          ),
        )
        ..transactions.add(
          LedgerTransaction(
            id: 1,
            userId: 'u1',
            categoryId: 1,
            accountId: 2,
            budgetId: 1,
            type: TransactionType.expense,
            amount: 40000,
            transactionDate: now,
            description: 'Kopi Susu',
          ),
        );
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);

      final container = createContainer(authRepo, store);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/anggaran');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kopi & Nongkrong').first);
      await tester.pumpAndSettle();

      expect(find.text('Transaksi di Anggaran Ini (1)'), findsOneWidget);
      expect(find.text('Kopi Susu'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Cross-period BudgetDetailDrawer + Catat pre-selects budget in budget month, evaluates impact accurately, and updates TransactionsPage budget filter',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final prevMonth = now.month == 1
          ? DateTime(now.year - 1, 12, 10)
          : DateTime(now.year, now.month - 1, 10);

      final store = InMemoryLedgerStore()
        ..budgets.add(
          Budget(
            id: 10,
            userId: 'u1',
            name: 'Dana Skripsi',
            categoryId: 1,
            limitAmount: 100000,
            month: prevMonth.month,
            year: prevMonth.year,
          ),
        )
        ..transactions.addAll([
          LedgerTransaction(
            id: 1,
            userId: 'u1',
            categoryId: 1,
            accountId: 1,
            budgetId: 10,
            type: TransactionType.expense,
            amount: 80000,
            transactionDate: prevMonth,
            description: 'Print Bab 1-3',
          ),
          LedgerTransaction(
            id: 2,
            userId: 'u1',
            categoryId: 1,
            accountId: 1,
            budgetId: null,
            type: TransactionType.expense,
            amount: 30000,
            transactionDate: prevMonth,
            description: 'Jajan Lain',
          ),
        ]);
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);

      final container = createContainer(authRepo, store);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Switch active period to previous month (not DateTime.now()'s month!)
      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(prevMonth.year, prevMonth.month);
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/anggaran');
      await tester.pumpAndSettle();

      // Open BudgetDetailDrawer for Dana Skripsi
      await tester.tap(find.text('Dana Skripsi').first);
      await tester.pumpAndSettle();
      expect(find.text('80%'), findsWidgets);
      expect(find.text('Print Bab 1-3'), findsOneWidget);

      // Tap Catat inside BudgetDetailDrawer -> must default date to prevMonth and pre-select Dana Skripsi
      await tester.tap(find.text('Catat').last);
      await tester.pumpAndSettle();

      expect(find.text('Anggaran Dana Skripsi'), findsOneWidget);
      await tester.tap(find.text('+25 rb'));
      await tester.pumpAndSettle();

      // 80.000 + 25.000 = 105.000 -> 105% (Overbudget!)
      expect(find.text('105%'), findsWidgets);

      await tester.enterText(
        find.widgetWithText(TextField, 'Contoh: Makan Siang'),
        'Jilid Hardcover',
      );
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();

      // Overbudget dialog must trigger for prevMonth budget
      expect(find.text('Peringatan Overbudget'), findsOneWidget);
      await tester.tap(find.text('Tetap Simpan'));
      await tester.pumpAndSettle();

      // BudgetDetailDrawer reflects new transaction & 105% immediately
      expect(find.text('Transaksi di Anggaran Ini (2)'), findsOneWidget);
      expect(find.text('Jilid Hardcover'), findsOneWidget);
      expect(find.text('105%'), findsWidgets);

      // Edit "Jilid Hardcover" inside BudgetDetailDrawer -> unlink from budget ("Tanpa anggaran")
      await tester.tap(find.text('Jilid Hardcover'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah Transaksi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tanpa anggaran').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perbarui Transaksi'));
      await tester.pumpAndSettle();

      // Immediately disappears from Dana Skripsi detail and returns to 80%
      expect(find.text('Transaksi di Anggaran Ini (1)'), findsOneWidget);
      expect(find.text('Jilid Hardcover'), findsNothing);
      expect(find.text('80%'), findsWidgets);

      await tester.tap(find.byTooltip('Tutup detail anggaran'));
      await tester.pumpAndSettle();

      // Navigate to Transaksi & verify Anggaran filter pill works
      container.read(appRouterProvider).go('/transaksi');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filter'));
      await tester.pumpAndSettle();
      expect(find.text('Anggaran:'), findsOneWidget);

      container.read(transactionsControllerProvider.notifier).setBudgetFilter(10);
      await tester.pumpAndSettle();
      expect(find.text('Print Bab 1-3'), findsOneWidget);
      expect(find.text('Jajan Lain'), findsNothing);
      expect(find.text('Jilid Hardcover'), findsNothing);

      // Cross-period impact preview test when activePeriod is current month and user picks prevMonth date
      container
          .read(ledgerPeriodProvider.notifier)
          .setPeriod(now.year, now.month);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catat').first);
      await tester.pumpAndSettle();

      // Tap Date field (currently today) and pick prevMonth day 15
      await tester.tap(find.text(DateFormatter.formatShort(now)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('Dana Skripsi'), findsOneWidget);
      await tester.tap(find.text('+25 rb'));
      await tester.pump();
      await tester.tap(find.text('Dana Skripsi'));
      await tester.pumpAndSettle();

      // Must evaluate against prevMonth's 80.000 existing spend -> 105% (NOT 25%!)
      expect(find.text('105%'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Mobile (375x812) with 1.3x textScale renders BudgetDetailDrawer without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final store = InMemoryLedgerStore()
        ..budgets.add(
          Budget(
            id: 1,
            userId: 'u1',
            name: 'Dana Kebutuhan Kuliah & Praktikum Semester Ini',
            categoryId: 1,
            limitAmount: 100000,
            month: now.month,
            year: now.year,
          ),
        )
        ..transactions.add(
          LedgerTransaction(
            id: 1,
            userId: 'u1',
            categoryId: 1,
            accountId: 2,
            budgetId: 1,
            type: TransactionType.expense,
            amount: 95000,
            transactionDate: now,
            description: 'Pembelian Modul & Fotokopi Materi',
          ),
        );
      final authRepo = FakeAuthRepository(initialUser: sampleUser);
      addTearDown(authRepo.dispose);

      final container = createContainer(authRepo, store);
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/anggaran');
      await tester.pumpAndSettle();

      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      final cardFinder = find.text('Dana Kebutuhan Kuliah & Praktikum Semester Ini').first;
      await tester.ensureVisible(cardFinder);
      await tester.pumpAndSettle();
      await tester.tap(cardFinder);
      await tester.pumpAndSettle();

      expect(find.text('Transaksi di Anggaran Ini (1)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
