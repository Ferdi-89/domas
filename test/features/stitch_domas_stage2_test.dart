import 'package:domas/app/app.dart';
import 'package:domas/app/router/app_router.dart';
import 'package:domas/core/theme/app_colors.dart';
import 'package:domas/features/accounts/application/accounts_providers.dart';
import 'package:domas/features/accounts/domain/cash_account.dart';
import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:domas/features/auth/domain/user_profile.dart';
import 'package:domas/features/budgets/application/budgets_providers.dart';
import 'package:domas/features/budgets/domain/budget.dart';
import 'package:domas/features/shopping_lists/application/shopping_lists_providers.dart';
import 'package:domas/features/shopping_lists/domain/shopping_list.dart';
import 'package:domas/features/split_bills/application/guest_bill_providers.dart';
import 'package:domas/features/split_bills/application/split_bills_providers.dart';
import 'package:domas/features/split_bills/domain/bill_calculation_service.dart';
import 'package:domas/features/split_bills/domain/split_bills_repository.dart';
import 'package:domas/features/subscriptions/application/subscriptions_providers.dart';
import 'package:domas/features/subscriptions/domain/subscription.dart';
import 'package:domas/features/transactions/application/transactions_providers.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'accounts/application/accounts_and_transactions_test.dart';
import 'auth/application/auth_controller_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const sampleUser = UserProfile(
    id: 'u1',
    name: 'Raka Mahendra',
    email: 'raka@kampus.id',
  );

  InMemoryLedgerStore createStage2Store() {
    final now = DateTime.now();
    final dueSoon = DateTime(now.year, now.month, now.day).add(
      const Duration(days: 2),
    );
    return InMemoryLedgerStore()
      ..accounts.clear()
      ..accounts.addAll([
        const CashAccount(
          id: 1,
          userId: 'u1',
          name: 'BCA',
          type: AccountType.bank,
          accountNumber: '5420819344',
          balance: 3200000,
        ),
        const CashAccount(
          id: 2,
          userId: 'u1',
          name: 'GoPay',
          type: AccountType.eWallet,
          accountNumber: '081234567890',
          balance: 1150000,
        ),
        const CashAccount(
          id: 3,
          userId: 'u1',
          name: 'Tunai',
          type: AccountType.cash,
          balance: 500000,
        ),
      ])
      ..categories.addAll([
        const TransactionCategory(
          id: 10,
          userId: 'u1',
          name: 'Kopi & Jajan',
          type: TransactionType.expense,
        ),
      ])
      ..transactions.addAll([
        // Makan & Minum: 72% of 1.000.000 -> Aman (green)
        LedgerTransaction(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          accountId: 2,
          budgetId: 1,
          type: TransactionType.expense,
          amount: 720000,
          transactionDate: now,
          description: 'Makan Bulanan',
        ),
        // Transportasi: 93% of 300.000 -> Hampir Habis (yellow)
        LedgerTransaction(
          id: 2,
          userId: 'u1',
          categoryId: 2,
          accountId: 2,
          budgetId: 2,
          type: TransactionType.expense,
          amount: 279000,
          transactionDate: now,
          description: 'KRL & Ojek',
        ),
        // Kopi & Jajan: 120% of 150.000 -> Over Budget (red)
        LedgerTransaction(
          id: 3,
          userId: 'u1',
          categoryId: 10,
          accountId: 3,
          budgetId: 3,
          type: TransactionType.expense,
          amount: 180000,
          transactionDate: now,
          description: 'Kopi Susu',
        ),
        // Income
        LedgerTransaction(
          id: 4,
          userId: 'u1',
          categoryId: 3,
          accountId: 1,
          type: TransactionType.income,
          amount: 3500000,
          transactionDate: now,
          description: 'Uang Saku Bulanan',
        ),
      ])
      ..budgets.addAll([
        Budget(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          limitAmount: 1000000,
          month: now.month,
          year: now.year,
        ),
        Budget(
          id: 2,
          userId: 'u1',
          categoryId: 2,
          limitAmount: 300000,
          month: now.month,
          year: now.year,
        ),
        Budget(
          id: 3,
          userId: 'u1',
          categoryId: 10,
          limitAmount: 150000,
          month: now.month,
          year: now.year,
        ),
      ])
      ..shoppingLists.add(
        const ShoppingList(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          accountId: 2,
          title: 'Belanja Mingguan',
        ),
      )
      ..shoppingItems.add(
        const ShoppingItem(
          id: 1,
          shoppingListId: 1,
          name: 'Beras 5kg',
          estimatedPrice: 75000,
        ),
      )
      ..subscriptions.add(
        Subscription(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          accountId: 2,
          serviceName: 'WiFi Kosan',
          amount: 150000,
          dueDay: dueSoon.day,
          nextDueDate: dueSoon,
        ),
      );
  }

  Future<void> seedSplitBills(InMemoryLedgerStore store) async {
    await FakeSplitBillsRepository(store).createSplitBill(
      const CreateSplitBillInput(
        title: 'Makan Malam Ayam Geprek',
        taxAmount: 22500,
        discountAmount: 7500,
        accountId: 1,
        paymentInfo: 'BCA 5420819344 a.n. Raka Mahendra',
        members: [
          CalculationMemberInput(
            key: 'raka',
            name: 'Raka Mahendra',
            isOwner: true,
          ),
          CalculationMemberInput(
            key: 'budi',
            name: 'Budi Santoso',
            phoneNumber: '081244910021',
          ),
        ],
        items: [
          CalculationItemInput(
            key: 'geprek',
            name: 'Paket Ayam Geprek',
            unitPrice: 150000,
            memberWeights: {'raka': 1, 'budi': 1},
          ),
        ],
      ),
    );
  }

  ProviderContainer createAppContainer(
    FakeAuthRepository repo,
    InMemoryLedgerStore store,
  ) {
    return ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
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
        guestBillRepositoryProvider
            .overrideWithValue(FakeGuestBillRepository(store)),
      ],
    );
  }

  testWidgets(
      'Stage 2 Desktop (1280x900): Anggaran, Split Bill, Laporan/Langganan, Profil, and Stage 1 Child Dialogs render and interact without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createStage2Store();
    await seedSplitBills(store);
    addTearDown(repo.dispose);

    final container = createAppContainer(repo, store);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InisiatorApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Anggaran & Daftar Belanja
    await tester.tap(find.text('Anggaran').first);
    await tester.pumpAndSettle();

    expect(find.text('Anggaran per Kategori'), findsOneWidget);
    expect(find.text('Aman'), findsOneWidget);
    expect(find.text('Hampir Habis'), findsOneWidget);
    expect(find.text('Over Budget'), findsOneWidget);
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('93%'), findsOneWidget);
    expect(find.text('120%'), findsOneWidget);

    // Check semantic Google progress bar colors
    final greenProgress = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).color == AppColors.googleGreen,
    );
    final yellowProgress = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).color == AppColors.googleYellow,
    );
    final redProgress = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).color == AppColors.googleRed,
    );
    expect(greenProgress, findsWidgets);
    expect(yellowProgress, findsWidgets);
    expect(redProgress, findsWidgets);

    // Open BudgetFormDialog
    await tester.tap(find.text('Buat Anggaran'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Anggaran Baru'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // Tap budget card to view detail & transactions inside that budget
    await tester.tap(find.text('Makan & Minum').first);
    await tester.pumpAndSettle();
    expect(find.text('Terpakai Saat Ini'), findsOneWidget);
    expect(find.text('Transaksi di Anggaran Ini (1)'), findsOneWidget);
    expect(find.text('Makan Bulanan'), findsOneWidget);
    expect(find.text('KRL & Ojek'), findsNothing);
    await tester.tap(find.byTooltip('Tutup detail anggaran'));
    await tester.pumpAndSettle();

    // ShoppingListPanel quick add
    expect(find.text('Belanja Mingguan'), findsOneWidget);
    expect(find.text('Beras 5kg'), findsOneWidget);

    // 2. Split Bill
    await tester.tap(find.text('Split Bill').first);
    await tester.pumpAndSettle();

    expect(find.text('Total Piutang'), findsOneWidget);
    expect(find.text('Tagihan Aktif'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
    expect(find.text('Lunas'), findsWidgets);
    expect(find.text('Makan Malam Ayam Geprek'), findsWidgets);
    expect(find.text('Salin Link Tamu'), findsOneWidget);
    expect(find.text('Tagih via WhatsApp'), findsOneWidget);
    expect(find.text('Kalkulator Split Bill'), findsOneWidget);
    expect(find.text('Ringkasan per Orang'), findsOneWidget);

    // Open Buat Split Bill drawer
    await tester.tap(find.text('Buat Split Bill'));
    await tester.pumpAndSettle();
    expect(find.text('Judul Tagihan'), findsOneWidget);
    expect(find.text('Simpan Split Bill'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // Mark Budi Santoso Lunas via Tandai Lunas pill
    await tester.ensureVisible(find.text('Tandai Lunas'));
    await tester.tap(find.text('Tandai Lunas'));
    await tester.pumpAndSettle();
    expect(find.text('Lunas ✓'), findsNWidgets(2));

    // 3. Laporan & Langganan
    await tester.tap(find.text('Laporan'));
    await tester.pumpAndSettle();

    expect(find.text('Total Pemasukan'), findsOneWidget);
    expect(find.text('Total Pengeluaran'), findsOneWidget);
    expect(find.text('Arus Kas Bersih'), findsOneWidget);
    expect(find.text('Tren Pemasukan & Pengeluaran'), findsOneWidget);
    expect(find.text('Rincian Pengeluaran'), findsOneWidget);
    expect(find.text('Distribusi Saldo Akun'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.byType(PieChart), findsOneWidget);

    // Switch to Weekly BarChart
    await tester.tap(find.text('Mingguan (M1–M4)'));
    await tester.pumpAndSettle();
    expect(find.byType(BarChart), findsOneWidget);

    // Switch to Langganan tab
    await tester.tap(find.text('Langganan'));
    await tester.pumpAndSettle();
    expect(find.text('Langganan Berkala'), findsOneWidget);
    expect(find.text('WiFi Kosan'), findsWidgets);
    expect(find.text('H-2 Jatuh Tempo'), findsOneWidget);

    // Open SubscriptionFormDialog
    await tester.tap(find.text('Tambah Langganan'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Langganan Berkala'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // Open PaySubscriptionDialog
    await tester.tap(find.text('Bayar Sekarang'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi Bayar Langganan'), findsOneWidget);
    await tester.tap(find.text('Konfirmasi Bayar'));
    await tester.pumpAndSettle();

    // 4. Profil
    container.read(appRouterProvider).go('/profil');
    await tester.pumpAndSettle();
    expect(find.text('Informasi Pribadi'), findsOneWidget);
    expect(find.text('Status Sinkronisasi'), findsOneWidget);
    expect(find.text('Sesi & Akun'), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Raka Wijaya');
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
    expect(find.text('Raka Wijaya'), findsWidgets);

    // 5. Stage 1 Child Dialogs: AccountFormDialog & CategoryManagerDialog
    container.read(appRouterProvider).go('/saldo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Tambah Akun'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Sumber Dana'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    container.read(appRouterProvider).go('/transaksi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kelola Kategori'));
    await tester.pumpAndSettle();
    expect(find.text('Kelola Kategori Transaksi'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(Icons.close),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Stage 2 Mobile (375x812): Anggaran, Split Bill, Guest Bill, Laporan, Langganan, and Profil render without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createStage2Store();
    await seedSplitBills(store);
    addTearDown(repo.dispose);

    final container = createAppContainer(repo, store);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InisiatorApp(),
      ),
    );
    await tester.pumpAndSettle();

    for (final path in const [
      '/anggaran',
      '/split-bill',
      '/langganan',
      '/laporan',
      '/profil',
    ]) {
      container.read(appRouterProvider).go(path);
      await tester.pumpAndSettle();
    }

    // Mobile Split Bill two-step detail check
    container.read(appRouterProvider).go('/split-bill');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Makan Malam Ayam Geprek'));
    await tester.pumpAndSettle();
    expect(find.text('Kembali ke Daftar'), findsOneWidget);
    expect(find.text('Kalkulator Split Bill'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Mobile GuestBillPage check (specifically guarding against 21px overflow)
    final guestToken = store.splitBills.first.bill.guestToken;
    container.read(appRouterProvider).go('/guest/bill/$guestToken');
    await tester.pumpAndSettle();
    expect(find.text('DOMAS · Struk Digital'), findsOneWidget);
    expect(find.text('Makan Malam Ayam Geprek'), findsOneWidget);
    expect(find.text('Salin Nomor Rekening'), findsOneWidget);
    expect(find.text('Kirim Bukti Transfer via WhatsApp'), findsOneWidget);
    expect(find.textContaining('081244910021'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Stage 2 Edge Cases: SplitBillFormDialog remove member/item, stale budget filter deletion, long shopping list dropdown on mobile, CategoryManagerDialog edit & error, and OutlinedButton foregroundColor',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createStage2Store()
      ..shoppingLists.add(
        const ShoppingList(
          id: 2,
          userId: 'u1',
          categoryId: 2,
          accountId: 2,
          title: 'Belanja Kebutuhan Kos Bulanan & Tugas Akhir Semester',
        ),
      );
    await seedSplitBills(store);
    addTearDown(repo.dispose);

    final container = createAppContainer(repo, store);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InisiatorApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Anggaran: stale categoryFilterId when filtered budget is deleted + long shopping list dropdown on 375px
    container.read(appRouterProvider).go('/anggaran');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    container.read(budgetsControllerProvider.notifier).setCategoryFilter(10);
    await tester.pumpAndSettle();
    expect(find.text('Kopi & Jajan'), findsWidgets);

    await container.read(budgetsControllerProvider.notifier).deleteBudget(3);
    await tester.pumpAndSettle();
    expect(container.read(budgetsControllerProvider).categoryFilterId, isNull);
    expect(find.text('Makan & Minum'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 2. Mobile SplitBillFormDialog: add & remove participant and item without disposed TextEditingController crash
    container.read(appRouterProvider).go('/split-bill');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buat Split Bill'));
    await tester.pumpAndSettle();

    // Add 3rd participant via quick-add
    await tester.enterText(
      find.widgetWithText(TextField, 'Tambah nama peserta...'),
      'Siti',
    );
    await tester.tap(find.text('Tambah').last);
    await tester.pumpAndSettle();
    expect(find.text('Peserta (3)'), findsOneWidget);

    // Remove 3rd participant
    await tester.ensureVisible(find.byTooltip('Hapus peserta').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus peserta').last);
    await tester.pumpAndSettle();
    expect(find.text('Peserta (2)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Add 2nd item, then remove it
    await tester.ensureVisible(find.text('Tambah Item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Item'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar Item (2)'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Hapus item').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus item').last);
    await tester.pumpAndSettle();
    expect(find.text('Daftar Item (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // 3. CategoryManagerDialog on 375px mobile: edit mode + empty submit shows error inside dialog
    container.read(appRouterProvider).go('/transaksi');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kelola Kategori'));
    await tester.pumpAndSettle();

    // Submit empty name should show error banner inside dialog
    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.textContaining('wajib'),
      ),
      findsOneWidget,
    );

    // Scroll to and tap edit on custom category "Kopi & Jajan"
    await tester.scrollUntilVisible(
      find.byTooltip('Ubah kategori'),
      120,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ubah kategori').first);
    await tester.pumpAndSettle();
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(Icons.close),
      ),
    );
    await tester.pumpAndSettle();

    // 4. ProfilePage OutlinedButton('Keluar') text actually uses red foregroundColor (not black onSurface)
    container.read(appRouterProvider).go('/profil');
    await tester.pumpAndSettle();
    final logoutText = tester.widget<Text>(find.text('Keluar'));
    final logoutStyle = DefaultTextStyle.of(
      tester.element(find.text('Keluar')),
    ).style;
    expect(logoutText.style?.color ?? logoutStyle.color, AppColors.onTintRed);
  });

  testWidgets(
      'Stage 2 Accessibility TextScaler 1.3x on Mobile (375x812): renders Stage 2 pages and GuestBillPage without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createStage2Store();
    await seedSplitBills(store);
    addTearDown(repo.dispose);

    final container = createAppContainer(repo, store);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InisiatorApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate off Stage 1 Beranda before enabling 1.3x textScale to isolate Stage 2 surfaces
    container.read(appRouterProvider).go('/anggaran');
    await tester.pumpAndSettle();

    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();

    for (final path in const [
      '/anggaran',
      '/split-bill',
      '/langganan',
      '/laporan',
      '/profil',
    ]) {
      container.read(appRouterProvider).go(path);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow at 1.3x textScale on $path',
      );
    }

    // SplitBill mobile detail at 1.3x
    container.read(appRouterProvider).go('/split-bill');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Makan Malam Ayam Geprek'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // GuestBillPage at 1.3x
    final guestToken = store.splitBills.first.bill.guestToken;
    container.read(appRouterProvider).go('/guest/bill/$guestToken');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SplitBillFormDialog assigns each item to 1 buyer by default instead of splitting equally',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createStage2Store();
    addTearDown(repo.dispose);

    final container = createAppContainer(repo, store);
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const InisiatorApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Split Bill').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buat Split Bill').first);
    await tester.pumpAndSettle();

    // Default label should be "Pesanan milik:" and NOT "Semua Rata"
    expect(find.text('Pesanan milik:'), findsOneWidget);
    expect(find.text('Semua Rata'), findsNothing);

    // Enter Item 1 price = 25000 (assigned solely to Raka Mahendra by default)
    final priceFinder = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Rp Harga',
    );
    await tester.enterText(priceFinder.first, '25000');
    await tester.pumpAndSettle();

    // Raka = Rp 25.000, Teman 1 = Rp 0 (not Rp 12.500 each!)
    expect(find.text('Rp 25.000'), findsWidgets);
    expect(find.text('Rp 0'), findsWidgets);

    // Add Item 2 with price = 10000 and tap 'Teman 1' chip on Item 2 (1-tap switch!)
    await tester.tap(find.text('Tambah Item'));
    await tester.pumpAndSettle();

    await tester.enterText(priceFinder.at(1), '10000');
    await tester.pumpAndSettle();

    final temanChipOnItem2 = find.widgetWithText(InkWell, 'Teman 1').last;
    await tester.ensureVisible(temanChipOnItem2);
    await tester.tap(temanChipOnItem2);
    await tester.pumpAndSettle();

    // Now Raka = Rp 25.000, Teman 1 = Rp 10.000, Total = Rp 35.000
    expect(find.text('Rp 35.000'), findsWidgets);
    expect(find.text('Rp 25.000'), findsWidgets);
    expect(find.text('Rp 10.000'), findsWidgets);

    // Toggling 'Patungan' on Item 2 splits Item 2 (10.000 -> 5.000 + 5.000)
    final patunganOnItem2 = find.widgetWithText(InkWell, 'Patungan').last;
    await tester.ensureVisible(patunganOnItem2);
    await tester.tap(patunganOnItem2);
    await tester.pumpAndSettle();

    expect(find.text('Patungan antara:'), findsOneWidget);
    expect(find.text('Rp 30.000'), findsWidgets);
    expect(find.text('Rp 5.000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
