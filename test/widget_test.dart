import 'package:domas/app/app.dart';
import 'package:domas/app/router/app_router.dart';
import 'package:domas/core/theme/app_colors.dart';
import 'package:domas/core/utils/formatters.dart';
import 'package:domas/core/widgets/brutalist_checkbox.dart';
import 'package:domas/core/widgets/brutalist_progress_bar.dart';
import 'package:domas/features/accounts/application/accounts_providers.dart';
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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'features/accounts/application/accounts_and_transactions_test.dart';
import 'features/auth/application/auth_controller_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  InMemoryLedgerStore createSeededStore() {
    final now = DateTime.now();
    return InMemoryLedgerStore()
      ..budgets.add(
        Budget(
          id: 1,
          userId: 'u1',
          categoryId: 1,
          limitAmount: 100000,
          month: now.month,
          year: now.year,
        ),
      );
  }

  group('Auth Guard & Auth Pages', () {
    testWidgets('redirects unauthenticated user to /login and supports login',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository();
      final store = createSeededStore();
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        ProviderScope(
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
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke DOMAS'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'raka@kampus.id',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'password123',
      );
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Total Saldo Sekarang'), findsOneWidget);
      expect(find.text('Raka Pratama'), findsOneWidget);
    });

    testWidgets(
        'allows public /guest/bill/:token route without login and handles invalid token safely',
        (tester) async {
      final repo = FakeAuthRepository();
      final store = createSeededStore();
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          guestBillRepositoryProvider
              .overrideWithValue(FakeGuestBillRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/guest/bill/token-tamu-001');
      await tester.pumpAndSettle();

      expect(find.text('Struk Tidak Ditemukan'), findsOneWidget);
      expect(
        find.text('Tautan Struk Tidak Valid atau Sudah Dihapus'),
        findsOneWidget,
      );
    });

    testWidgets(
        'renders valid public /guest/bill/:uuid receipt on mobile without login, phone leak, or overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository();
      final store = createSeededStore();
      final createdBundle =
          await FakeSplitBillsRepository(store).createSplitBill(
        const CreateSplitBillInput(
          title: 'Makan Malam Bareng',
          taxAmount: 10000,
          accountId: 1,
          paymentInfo: 'Bank BCA 8820-4910 a.n. Raka Pratama',
          members: [
            CalculationMemberInput(
              key: 'raka',
              name: 'Raka Pratama',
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
              key: 'sate',
              name: 'Nasi Goreng Spesial',
              unitPrice: 50000,
              memberWeights: {'raka': 1, 'budi': 1},
            ),
          ],
        ),
      );
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          guestBillRepositoryProvider
              .overrideWithValue(FakeGuestBillRepository(store)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      container
          .read(appRouterProvider)
          .go('/guest/bill/${createdBundle.bill.guestToken}');
      await tester.pumpAndSettle();

      expect(find.text('DOMAS · Struk Digital'), findsOneWidget);
      expect(find.text('Makan Malam Bareng'), findsOneWidget);
      expect(find.text('Belum Lunas'), findsOneWidget);
      expect(find.text('Salin Nomor Rekening'), findsOneWidget);
      expect(find.text('Kirim Bukti Transfer via WhatsApp'), findsOneWidget);
      expect(find.text('Struk Digital DOMAS · Tanpa Perlu Login'), findsOneWidget);

      // Pastikan nomor HP peserta tidak pernah dirender di Guest Webview publik.
      expect(find.textContaining('081244910021'), findsNothing);
      expect(find.textContaining('6281244910021'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group(
      'DOMAS Authenticated Shell, Beranda, Saldo, Transaksi & Anggaran',
      () {
    const sampleUser = UserProfile(
      id: 'u1',
      name: 'Raka Pratama',
      email: 'raka@kampus.id',
    );

    testWidgets(
        'renders Beranda Overview, triggers Overbudget confirmation, and updates Anggaran & Alert real-time',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore();
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        ProviderScope(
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
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Beranda Overview checks
      expect(find.text('DOMAS'), findsOneWidget);
      expect(find.text('Total Saldo Sekarang'), findsOneWidget);
      expect(find.text('Pemasukan Bulan Ini'), findsOneWidget);
      expect(find.text('Pengeluaran Bulan Ini'), findsOneWidget);
      expect(find.text('Pengeluaran per Kategori'), findsOneWidget);

      final now = DateTime.now();
      final currentPeriodLabel =
          DateFormatter.formatMonthYearShort(now.year, now.month);
      expect(find.text(currentPeriodLabel), findsWidgets);

      // Navigate to Saldo
      await tester.tap(find.text('Saldo'));
      await tester.pumpAndSettle();
      expect(find.text('+ Tambah Akun'), findsOneWidget);
      expect(find.text('BCA Kas'), findsOneWidget);

      // Open Drawer and enter Rp 110.000 (over 100.000 budget limit!)
      await tester.tap(find.text('Catat'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Transaksi'), findsOneWidget);

      await tester.tap(find.text('+100 rb'));
      await tester.pump();
      await tester.tap(find.text('+10 rb'));
      await tester.pump();
      await tester.tap(find.text('Makan & Minum').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();

      // UC-14 Overbudget Confirmation Dialog appears
      expect(find.text('Peringatan Overbudget'), findsOneWidget);
      await tester.tap(find.text('Tetap Simpan'));
      await tester.pumpAndSettle();

      // Check Anggaran shows Over Budget real-time
      await tester.tap(find.text('Anggaran').first);
      await tester.pumpAndSettle();
      expect(find.text('Anggaran per Kategori'), findsOneWidget);
      expect(find.text('Over Budget'), findsOneWidget);
      expect(find.text('110%'), findsOneWidget);
    });

    testWidgets(
        'ShoppingListPanel supports quick add and auto-deduct budget confirmation',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore()
        ..shoppingLists.add(
          const ShoppingList(
            id: 1,
            userId: 'u1',
            categoryId: 1,
            accountId: 2,
            title: 'Belanja Mingguan',
          ),
        );
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        ProviderScope(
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
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Anggaran').first);
      await tester.pumpAndSettle();

      expect(find.text('Belanja Mingguan'), findsOneWidget);
      expect(find.text('Terhubung: Makan & Minum'), findsOneWidget);

      // Quick-add item
      await tester.enterText(
        find.widgetWithText(TextField, '+ Ketik item belanja baru...'),
        'Makan Siang Kantin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Rp Estimasi'),
        '25000',
      );
      await tester.ensureVisible(find.text('Tambah'));
      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();

      expect(find.text('Makan Siang Kantin'), findsOneWidget);

      // Mark purchased -> opens PurchaseConfirmDialog
      final checkBoxWidget = find.byWidgetPredicate(
        (w) =>
            w is AnimatedContainer &&
            w.constraints?.minWidth == 22 &&
            w.constraints?.minHeight == 22,
      );
      await tester.ensureVisible(checkBoxWidget.first);
      await tester.tap(checkBoxWidget.first);
      await tester.pumpAndSettle();

      expect(find.text('Konfirmasi Pembelian'), findsOneWidget);
      await tester.tap(find.text('Catat Pembelian'));
      await tester.pumpAndSettle();

      expect(find.text('Tercatat'), findsOneWidget);
      expect(
        find.textContaining('dicatat sebagai pengeluaran'),
        findsOneWidget,
      );
    });

    testWidgets('renders mobile Beranda & Anggaran without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore()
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
            name: 'Kopi Susu Kampus',
            estimatedPrice: 18000,
          ),
        );
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        ProviderScope(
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
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total Saldo Sekarang'), findsOneWidget);
      expect(find.text('Anggaran'), findsWidgets);

      await tester.tap(find.text('Anggaran').last);
      await tester.pumpAndSettle();
      expect(find.text('Anggaran per Kategori'), findsOneWidget);
      expect(find.text('Kopi Susu Kampus'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'SplitBillPage supports Desktop master-detail, QR modal, mark paid, and settlement without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore();
      await FakeSplitBillsRepository(store).createSplitBill(
        const CreateSplitBillInput(
          title: 'Makan Malam Bareng',
          taxAmount: 10000,
          accountId: 1,
          paymentInfo: 'BCA Kas (8820-4910)',
          members: [
            CalculationMemberInput(
              key: 'raka',
              name: 'Raka Pratama',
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
              key: 'sate',
              name: 'Nasi Goreng Spesial',
              unitPrice: 50000,
              memberWeights: {'raka': 1, 'budi': 1},
            ),
          ],
        ),
      );
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        ProviderScope(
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
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Split Bill'));
      await tester.pumpAndSettle();

      expect(find.text('Total Piutang'), findsOneWidget);
      expect(find.text('Makan Malam Bareng'), findsWidgets);
      expect(find.text('Budi Santoso'), findsWidgets);

      // Show QR Dialog
      await tester.ensureVisible(find.text('Tampilkan QR'));
      await tester.tap(find.text('Tampilkan QR'));
      await tester.pumpAndSettle();
      expect(find.text('QR Struk Digital Tamu'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();

      // Mark Budi Lunas
      await tester.ensureVisible(find.text('Tandai Lunas'));
      await tester.tap(find.text('Tandai Lunas'));
      await tester.pumpAndSettle();
      expect(find.text('Lunas ✓'), findsNWidgets(2));

      // Complete & settle split bill
      await tester.ensureVisible(find.text('Tutup Acara'));
      await tester.tap(find.text('Tutup Acara'));
      await tester.pumpAndSettle();
      expect(find.text('Tutup Acara & Catat Pemasukan'), findsOneWidget);
      await tester.tap(find.text('Tutup Acara').last);
      await tester.pumpAndSettle();

      expect(find.text('Semua lunas'), findsOneWidget);
    });

    testWidgets(
        'SplitBillPage renders mobile two-step master-detail without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore();
      await FakeSplitBillsRepository(store).createSplitBill(
        const CreateSplitBillInput(
          title: 'Kopi Kerja Kelompok',
          members: [
            CalculationMemberInput(
              key: 'raka',
              name: 'Raka Pratama',
              isOwner: true,
            ),
            CalculationMemberInput(
              key: 'andi',
              name: 'Andi Wijaya',
              phoneNumber: '082188773310',
            ),
          ],
          items: [
            CalculationItemInput(
              key: 'kopi',
              name: 'Kopi Susu',
              unitPrice: 40000,
              memberWeights: {'raka': 1, 'andi': 1},
            ),
          ],
        ),
      );
      addTearDown(repo.dispose);

      final container = ProviderContainer(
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
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/split-bill');
      await tester.pumpAndSettle();

      expect(find.text('Kopi Kerja Kelompok'), findsOneWidget);
      await tester.tap(find.text('Kopi Kerja Kelompok'));
      await tester.pumpAndSettle();

      expect(find.text('Kembali ke Daftar'), findsOneWidget);
      expect(find.text('Andi Wijaya'), findsWidgets);
      await tester.tap(find.text('Kembali ke Daftar'));
      await tester.pumpAndSettle();
      expect(find.text('Kembali ke Daftar'), findsNothing);
    });

    testWidgets(
        'LanggananLaporanPage shows H-3 alert, pays subscription, switches tabs, and exports CSV without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final dueSoon = DateTime(now.year, now.month, now.day).add(
        const Duration(days: 2),
      );
      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore()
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
      addTearDown(repo.dispose);

      final container = ProviderContainer(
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
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate to Langganan
      container.read(appRouterProvider).go('/langganan');
      await tester.pumpAndSettle();

      expect(find.text('Langganan Berkala'), findsOneWidget);
      expect(find.text('Total Pemasukan'), findsOneWidget);
      expect(find.text('H-2 Jatuh Tempo'), findsOneWidget);

      // Pay subscription via dialog
      await tester.ensureVisible(find.text('Bayar Sekarang'));
      await tester.tap(find.text('Bayar Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Bayar Langganan'), findsOneWidget);
      await tester.tap(find.text('Konfirmasi Bayar'));
      await tester.pumpAndSettle();

      expect(find.text('1 Layanan'), findsWidgets);

      // Export CSV opens CSV dialog with summary
      await tester.ensureVisible(find.text('Ekspor CSV'));
      await tester.tap(find.text('Ekspor CSV'));
      await tester.pumpAndSettle();
      expect(find.text('Ekspor CSV Laporan'), findsOneWidget);
      await tester.tap(find.text('Tutup'));
      await tester.pumpAndSettle();
    });

    testWidgets('LanggananLaporanPage renders mobile viewport without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final dueSoon = DateTime(now.year, now.month, now.day).add(
        const Duration(days: 1),
      );
      final repo = FakeAuthRepository(initialUser: sampleUser);
      final store = createSeededStore()
        ..subscriptions.add(
          Subscription(
            id: 1,
            userId: 'u1',
            categoryId: 1,
            accountId: 2,
            serviceName: 'Spotify Student',
            amount: 27500,
            dueDay: dueSoon.day,
            nextDueDate: dueSoon,
          ),
        );
      addTearDown(repo.dispose);

      final container = ProviderContainer(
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
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go('/langganan');
      await tester.pumpAndSettle();

      expect(find.text('Langganan Berkala'), findsOneWidget);
      expect(find.text('Spotify Student'), findsWidgets);

      await tester.tap(find.text('Laporan').last);
      await tester.pumpAndSettle();
      expect(find.text('Total Pemasukan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders all authenticated modules without overflow across Mobile (375px), Tablet (768px), and Desktop (1280px)',
        (tester) async {
      final now = DateTime.now();
      final dueSoon = DateTime(now.year, now.month, now.day).add(
        const Duration(days: 2),
      );

      for (final viewport in const [
        Size(375, 812),
        Size(390, 844),
        Size(768, 1024),
        Size(1280, 900),
      ]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final repo = FakeAuthRepository(initialUser: sampleUser);
        final store = createSeededStore()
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
              name: 'Kopi Kampus',
              estimatedPrice: 18000,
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
        await FakeSplitBillsRepository(store).createSplitBill(
          const CreateSplitBillInput(
            title: 'Makan Malam Bareng',
            members: [
              CalculationMemberInput(
                key: 'raka',
                name: 'Raka Pratama',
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
                key: 'sate',
                name: 'Sate Ayam',
                unitPrice: 60000,
                memberWeights: {'raka': 1, 'budi': 1},
              ),
            ],
          ),
        );

        final container = ProviderContainer(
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

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const InisiatorApp(),
          ),
        );
        await tester.pumpAndSettle();

        for (final path in const [
          '/beranda',
          '/saldo',
          '/transaksi',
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
            reason: 'Unexpected exception on $path at $viewport',
          );
        }

        await tester.pumpWidget(const SizedBox.shrink());
        container.dispose();
        repo.dispose();
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  group('Design System Core Widgets', () {
    testWidgets('BrutalistCheckbox toggles state', (tester) async {
      var checked = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return BrutalistCheckbox(
                  value: checked,
                  onChanged: (next) => setState(() => checked = next),
                );
              },
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.check), findsNothing);
      await tester.tap(find.byType(BrutalistCheckbox));
      await tester.pump();
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('BrutalistProgressBar uses semantic threshold colors',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                BrutalistProgressBar(ratio: 0.75),
                BrutalistProgressBar(ratio: 0.84),
                BrutalistProgressBar(ratio: 1.10),
              ],
            ),
          ),
        ),
      );

      final coloredBoxes = tester
          .widgetList<FractionallySizedBox>(find.byType(FractionallySizedBox))
          .map((box) => ((box.child! as Container).decoration! as BoxDecoration).color)
          .toList();

      expect(coloredBoxes, [
        AppColors.safeGreen,
        AppColors.warningAmber,
        AppColors.dangerRed,
      ]);
    });
  });
}
