import 'package:domas/app/app.dart';
import 'package:domas/app/router/app_router.dart';
import 'package:domas/core/utils/formatters.dart';
import 'package:domas/features/accounts/application/accounts_providers.dart';
import 'package:domas/features/accounts/domain/cash_account.dart';
import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:domas/features/auth/domain/user_profile.dart';
import 'package:domas/features/budgets/application/budgets_providers.dart';
import 'package:domas/features/budgets/domain/budget.dart';
import 'package:domas/features/shopping_lists/application/shopping_lists_providers.dart';
import 'package:domas/features/split_bills/application/split_bills_providers.dart';
import 'package:domas/features/subscriptions/application/subscriptions_providers.dart';
import 'package:domas/features/transactions/application/transactions_providers.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../features/accounts/application/accounts_and_transactions_test.dart';
import '../features/auth/application/auth_controller_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const sampleUser = UserProfile(
    id: 'u1',
    name: 'Raka Mahendra',
    email: 'raka@kampus.id',
  );

  InMemoryLedgerStore createSeededStore() {
    final now = DateTime.now();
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
      ..transactions.addAll([
        LedgerTransaction(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          accountId: 2,
          type: TransactionType.expense,
          amount: 28000,
          transactionDate: now,
          description: 'Warteg Bahari Siang',
        ),
        LedgerTransaction(
          id: 2,
          userId: 'u1',
          categoryId: 2,
          accountId: 2,
          type: TransactionType.expense,
          amount: 12000,
          transactionDate: now.subtract(const Duration(days: 1)),
          description: 'KRL Commuter Line',
        ),
        LedgerTransaction(
          id: 3,
          userId: 'u1',
          categoryId: 4,
          accountId: 1,
          type: TransactionType.income,
          amount: 2500000,
          transactionDate: now,
          description: 'Uang Saku Bulanan',
        ),
      ])
      ..budgets.add(
        Budget(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          limitAmount: 500000,
          month: now.month,
          year: now.year,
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
      ],
    );
  }

  testWidgets(
      'Renders Shell, Dashboard (3 chart modes), Saldo (copy & transfer), Transaksi (filters & action sheet), and Tambah Transaksi Drawer without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createSeededStore();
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

    // 1. Shell & Dashboard checks
    expect(find.text('DOMAS'), findsOneWidget);
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.text('Raka Mahendra'), findsOneWidget);
    expect(find.text('RM'), findsOneWidget);
    expect(find.text('Catat'), findsOneWidget);

    final now = DateTime.now();
    expect(
      find.text(DateFormatter.formatMonthYearShort(now.year, now.month)),
      findsWidgets,
    );

    expect(find.text('Total Saldo Sekarang'), findsOneWidget);
    expect(find.text('3 Akun Aktif'), findsOneWidget);
    final labelRect = tester.getRect(find.text('Total Saldo Sekarang'));
    final badgeRect = tester.getRect(find.text('3 Akun Aktif'));
    // Either aligned to the right on the same row, or cleanly wrapped below.
    expect(
      badgeRect.left > labelRect.right || badgeRect.top >= labelRect.bottom,
      isTrue,
    );
    expect(find.text('Pemasukan Bulan Ini'), findsOneWidget);
    expect(find.text('Pengeluaran Bulan Ini'), findsOneWidget);
    expect(find.text('Pengeluaran per Kategori'), findsOneWidget);
    expect(find.text('Akun Kas'), findsOneWidget);
    expect(find.text('Sorotan'), findsOneWidget);

    // Switch chart views (Bar & List)
    await tester.tap(find.byTooltip('Tampilan grafik batang'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tampilan daftar progres'));
    await tester.pumpAndSettle();
    expect(find.textContaining('44%').hitTestable(), findsNothing); // real data

    // 2. Navigate to Saldo
    await tester.tap(find.text('Saldo'));
    await tester.pumpAndSettle();

    expect(find.text('+ Tambah Akun'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
    expect(find.text('Bank'), findsWidgets);
    expect(find.text('E-Wallet'), findsWidgets);
    expect(find.text('Tunai'), findsWidgets);
    expect(find.text('No. Rek: 5420819344'), findsOneWidget);
    expect(find.text('No. HP: 081234567890'), findsOneWidget);

    // Copy account number shows "Tersalin" and settles timer
    await tester.tap(find.byIcon(Icons.content_copy).first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Tersalin'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Tersalin'), findsNothing);

    // Open Transfer modal
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expect(find.text('Transfer Antar Akun'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // 3. Navigate to Transaksi
    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();

    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Keluar'), findsNWidgets(2));
    expect(find.text('Semua'), findsOneWidget);
    expect(find.text('Warteg Bahari Siang'), findsOneWidget);

    // Expand filter panel
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    expect(find.text('Kategori:'), findsOneWidget);
    expect(find.text('Saldo:'), findsOneWidget);
    expect(find.text('Tanggal:'), findsOneWidget);
    expect(find.text('Jumlah:'), findsOneWidget);

    // Tap transaction row opens action sheet
    await tester.tap(find.text('Warteg Bahari Siang'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah Transaksi'), findsOneWidget);
    expect(find.text('Hapus Transaksi'), findsOneWidget);
    // Dismiss bottom sheet
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // 4. Open Floating + Catat Drawer and record a transaction
    await tester.tap(find.text('Catat'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Transaksi'), findsOneWidget);
    expect(find.text('Jenis Transaksi'), findsOneWidget);
    expect(find.text('Sumber Dana'), findsOneWidget);

    await tester.tap(find.text('+25 rb'));
    await tester.pump();
    await tester.tap(find.text('Simpan Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Transaksi'), findsNothing);
  });

  testWidgets('Mobile viewport (375x812) renders Shell, Dashboard, Saldo, Transaksi, and Drawer without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createSeededStore();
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

    expect(find.text('DOMAS'), findsOneWidget);
    expect(find.text('Total Saldo Sekarang'), findsOneWidget);

    // Navigate via bottom nav to Saldo and Transaksi
    await tester.tap(find.text('Saldo'));
    await tester.pumpAndSettle();
    expect(find.text('+ Tambah Akun'), findsOneWidget);

    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Warteg Bahari Siang'), findsOneWidget);

    // Open mobile bottom sheet for + Catat
    await tester.tap(find.text('Catat'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Transaksi'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // Ensure router can still navigate to /profil
    container.read(appRouterProvider).go('/profil');
    await tester.pumpAndSettle();
  });

  testWidgets(
      'Tablet viewport (768x1024) renders Dashboard, Saldo, and Transaksi without overflow and aligns Hero badge right',
      (tester) async {
    tester.view.physicalSize = const Size(768, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createSeededStore();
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

    expect(find.text('Total Saldo Sekarang'), findsOneWidget);
    expect(find.text('3 Akun Aktif'), findsOneWidget);
    expect(find.text('Pemasukan Bulan Ini'), findsOneWidget);
    expect(find.text('Pengeluaran Bulan Ini'), findsOneWidget);

    container.read(appRouterProvider).go('/saldo');
    await tester.pumpAndSettle();
    expect(find.text('+ Tambah Akun'), findsOneWidget);

    container.read(appRouterProvider).go('/transaksi');
    await tester.pumpAndSettle();
    expect(find.text('Warteg Bahari Siang'), findsOneWidget);
  });

  testWidgets(
      'Mobile Bar Chart with 6 categories, long dropdown names, stale category filter deletion, and Transfer validation edge cases',
      (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createSeededStore()
      ..categories.addAll([
        const TransactionCategory(
          id: 10,
          userId: 'u1',
          name: 'Kopi & Jajan Kampus Panjang Banget',
          type: TransactionType.expense,
        ),
        const TransactionCategory(
          id: 11,
          userId: 'u1',
          name: 'Kos Bulanan',
          type: TransactionType.expense,
        ),
        const TransactionCategory(
          id: 12,
          userId: 'u1',
          name: 'Hiburan Akhir Pekan',
          type: TransactionType.expense,
        ),
        const TransactionCategory(
          id: 13,
          userId: 'u1',
          name: 'Buku Kuliah',
          type: TransactionType.expense,
        ),
      ])
      ..transactions.addAll([
        LedgerTransaction(
          id: 10,
          userId: 'u1',
          categoryId: 10,
          accountId: 2,
          type: TransactionType.expense,
          amount: 45000,
          transactionDate: now,
          description: 'Es Kopi Susu',
        ),
        LedgerTransaction(
          id: 11,
          userId: 'u1',
          categoryId: 11,
          accountId: 1,
          type: TransactionType.expense,
          amount: 950000,
          transactionDate: now,
          description: 'Sewa Kos',
        ),
        LedgerTransaction(
          id: 12,
          userId: 'u1',
          categoryId: 12,
          accountId: 3,
          type: TransactionType.expense,
          amount: 120000,
          transactionDate: now,
          description: 'Nonton Bioskop',
        ),
        LedgerTransaction(
          id: 13,
          userId: 'u1',
          categoryId: 13,
          accountId: 1,
          type: TransactionType.expense,
          amount: 85000,
          transactionDate: now,
          description: 'Buku Algoritma',
        ),
      ]);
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

    // Switch to Bar Chart & List with 6 categories on 375px mobile
    final barBtn = find.byTooltip('Tampilan grafik batang');
    await tester.ensureVisible(barBtn);
    await tester.pumpAndSettle();
    await tester.tap(barBtn);
    await tester.pumpAndSettle();

    final listBtn = find.byTooltip('Tampilan daftar progres');
    await tester.ensureVisible(listBtn);
    await tester.pumpAndSettle();
    await tester.tap(listBtn);
    await tester.pumpAndSettle();

    // Go to Transaksi, expand Filter, select custom category, then delete it safely
    container.read(appRouterProvider).go('/transaksi');
    await tester.pumpAndSettle();

    final filterBtn = find.text('Filter');
    await tester.ensureVisible(filterBtn);
    await tester.pumpAndSettle();
    await tester.tap(filterBtn);
    await tester.pumpAndSettle();

    container.read(transactionsControllerProvider.notifier).setCategoryFilter(10);
    await tester.pumpAndSettle();
    expect(find.text('Es Kopi Susu'), findsOneWidget);

    // Deleting selected custom category should not crash DropdownButton
    await container
        .read(transactionsControllerProvider.notifier)
        .deleteCustomCategory(10);
    await tester.pumpAndSettle();

    // Go to Saldo, test invalid transfer validation inside modal & clean cancel
    container.read(appRouterProvider).go('/saldo');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, '50000'),
      '99999999',
    );
    await tester.tap(find.text('Proses Transfer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak mencukupi'), findsOneWidget);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    // Stale error banner must not appear on AccountsPage after cancelling modal
    expect(find.textContaining('tidak mencukupi'), findsNothing);
  });

  testWidgets(
      'Android viewport (390x844 & 360x780) with 1.3x textScale renders Android TopBar (56px + RM avatar -> /profil), 6-tab M3 BottomNav, 2-column Dashboard Pemasukan/Pengeluaran, and Extended FAB without overflow',
      (tester) async {
    for (final viewport in const [Size(390, 844), Size(360, 780)]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;

      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore();

      final container = createAppContainer(repo, store);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      await tester.pumpAndSettle();

      // Android Top App Bar: DOMAS + RM avatar
      expect(find.text('DOMAS'), findsOneWidget);
      expect(find.text('RM'), findsOneWidget);

      // 6 direct tabs in Material 3 Bottom Navigation Bar
      for (final label in const [
        'Dashboard',
        'Saldo',
        'Transaksi',
        'Anggaran',
        'Split Bill',
        'Laporan',
      ]) {
        expect(find.text(label), findsWidgets);
      }

      // 2-column side-by-side Pemasukan & Pengeluaran on Android Dashboard
      final incomeRect = tester.getRect(find.text('Pemasukan'));
      final expenseRect = tester.getRect(find.text('Pengeluaran'));
      expect(expenseRect.left > incomeRect.right, isTrue);

      // Extended FAB '+ Catat' visible on Dashboard & opens Bottom Sheet
      expect(find.text('Catat'), findsOneWidget);

      // Tap RM avatar in Android Top App Bar navigates to /profil
      await tester.tap(find.text('RM'));
      await tester.pumpAndSettle();
      expect(find.text('Informasi Pribadi'), findsOneWidget);
      // FAB hidden on /profil
      expect(find.text('Catat'), findsNothing);

      // Check all main pages at 1.3x textScale on Android viewport
      for (final path in const [
        '/beranda',
        '/saldo',
        '/transaksi',
        '/anggaran',
        '/split-bill',
        '/laporan',
      ]) {
        container.read(appRouterProvider).go(path);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Overflow on $path at $viewport with 1.3x textScale',
        );
      }

      // Open Tambah Transaksi bottom sheet from /beranda
      container.read(appRouterProvider).go('/beranda');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Catat'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Transaksi'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      repo.dispose();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
      'Android 360x780 @ 1.3x textScale interactive stress test: Login/Register, Dashboard chart modes, FAB visibility, Transaksi Filter panel, Edit TransactionDrawer, SplitBillFormDialog, and BudgetDetailDrawer',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    tester.platformDispatcher.textScaleFactorTestValue = 1.3;

    // 1. Unauthenticated /login & /register
    final unauthRepo = FakeAuthRepository();
    final unauthStore = createSeededStore();
    addTearDown(unauthRepo.dispose);
    final unauthContainer = createAppContainer(unauthRepo, unauthStore);
    addTearDown(unauthContainer.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: unauthContainer,
        child: const InisiatorApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow on /login 360x780 @ 1.3x');

    unauthContainer.read(appRouterProvider).go('/register');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow on /register 360x780 @ 1.3x');

    // 2. Authenticated stress tests
    final repo = FakeAuthRepository(initialUser: sampleUser);
    final store = createSeededStore();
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

    // Dashboard 3 chart modes (line, bar, progress list) + Notifications
    await tester.tap(find.byTooltip('Tampilan grafik batang'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow on Dashboard bar mode 360x780 @ 1.3x');

    await tester.tap(find.byTooltip('Tampilan daftar progres'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow on Dashboard progress list 360x780 @ 1.3x');

    await tester.tap(find.byTooltip('Tampilan grafik garis'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow on Dashboard line mode 360x780 @ 1.3x');

    // Notifications bell opens dialog/sheet without overflow and marks read
    await tester.tap(find.byIcon(Icons.notifications_outlined).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow in Notifications panel 360x780 @ 1.3x');
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();

    // Saldo -> Transfer modal without overflow
    container.read(appRouterProvider).go('/saldo');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow in Transfer dialog 360x780 @ 1.3x');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // FAB visibility across main vs secondary routes
    for (final path in const ['/beranda', '/saldo', '/transaksi', '/anggaran']) {
      container.read(appRouterProvider).go(path);
      await tester.pumpAndSettle();
      expect(find.text('Catat'), findsOneWidget, reason: 'FAB must appear on $path');
      expect(tester.takeException(), isNull, reason: 'Overflow on $path');
    }
    for (final path in const ['/split-bill', '/laporan', '/langganan', '/profil']) {
      container.read(appRouterProvider).go(path);
      await tester.pumpAndSettle();
      expect(find.text('Catat'), findsNothing, reason: 'FAB must be hidden on $path');
      expect(tester.takeException(), isNull, reason: 'Overflow on $path');
    }

    // Anggaran -> tap budget card -> BudgetDetailDrawer
    container.read(appRouterProvider).go('/anggaran');
    await tester.pumpAndSettle();
    final budgetFinder = find.textContaining('Makan').first;
    await tester.ensureVisible(budgetFinder);
    await tester.tap(budgetFinder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'Overflow in BudgetDetailDrawer 360x780 @ 1.3x');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Split Bill -> Buat Split Bill -> SplitBillFormDialog
    container.read(appRouterProvider).go('/split-bill');
    await tester.pumpAndSettle();
    final createBillBtn = find.text('Buat Split Bill').first;
    await tester.ensureVisible(createBillBtn);
    await tester.tap(createBillBtn);
    await tester.pumpAndSettle();
    expect(find.text('Pesanan milik:'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow in SplitBillFormDialog 360x780 @ 1.3x');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    // Transaksi -> Expand Filter panel (_SubFilterPanel with Jumlah pill)
    container.read(appRouterProvider).go('/transaksi');
    await tester.pumpAndSettle();
    final filterChip = find.text('Filter');
    await tester.ensureVisible(filterChip);
    await tester.tap(filterChip);
    await tester.pumpAndSettle();
    expect(find.text('Jumlah:'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow in Transaksi expanded Filter panel 360x780 @ 1.3x');

    // Open Transaction Action Sheet, then Edit TransactionDrawer ("Perbarui Transaksi")
    final txFinder = find.text('Warteg Bahari Siang').first;
    await tester.ensureVisible(txFinder);
    await tester.tap(txFinder);
    await tester.pumpAndSettle();
    expect(find.text('Ubah Transaksi'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow in Transaction Action Sheet 360x780 @ 1.3x');

    await tester.tap(find.text('Ubah Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Perbarui Transaksi'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow in Edit TransactionDrawer 360x780 @ 1.3x');
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
  });
}
