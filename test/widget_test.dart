import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:inisiator/app/app.dart';
import 'package:inisiator/app/router/app_router.dart';
import 'package:inisiator/core/theme/app_colors.dart';
import 'package:inisiator/core/utils/formatters.dart';
import 'package:inisiator/core/widgets/brutalist_checkbox.dart';
import 'package:inisiator/core/widgets/brutalist_progress_bar.dart';
import 'package:inisiator/features/accounts/application/accounts_providers.dart';
import 'package:inisiator/features/auth/application/auth_providers.dart';
import 'package:inisiator/features/auth/domain/user_profile.dart';
import 'package:inisiator/features/budgets/application/budgets_providers.dart';
import 'package:inisiator/features/budgets/domain/budget.dart';
import 'package:inisiator/features/shopping_lists/application/shopping_lists_providers.dart';
import 'package:inisiator/features/shopping_lists/domain/shopping_list.dart';
import 'package:inisiator/features/split_bills/application/guest_bill_providers.dart';
import 'package:inisiator/features/split_bills/application/split_bills_providers.dart';
import 'package:inisiator/features/split_bills/domain/bill_calculation_service.dart';
import 'package:inisiator/features/split_bills/domain/split_bills_repository.dart';
import 'package:inisiator/features/subscriptions/application/subscriptions_providers.dart';
import 'package:inisiator/features/subscriptions/domain/subscription.dart';
import 'package:inisiator/features/transactions/application/transactions_providers.dart';
import 'package:material_ui/material_ui.dart';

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

      expect(find.text('Masuk ke Akun'), findsOneWidget);
      expect(find.text('MASUK KE LEDGER'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'raka@kampus.id',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'password123',
      );
      await tester.tap(find.text('MASUK KE LEDGER'));
      await tester.pumpAndSettle();

      expect(find.text('SALDO KAS (AKTIF)'), findsOneWidget);
      expect(find.text('Raka Pratama'), findsOneWidget);
    });

    testWidgets('allows public /guest/bill/:token route without login and handles invalid token safely',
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

      expect(find.text('STRUK TIDAK DITEMUKAN'), findsOneWidget);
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
              key: 'nasgor_raka',
              name: 'Nasi Goreng Raka',
              unitPrice: 25000,
              assignedMemberKey: 'raka',
            ),
            CalculationItemInput(
              key: 'nasgor_budi',
              name: 'Nasi Goreng Budi',
              unitPrice: 25000,
              assignedMemberKey: 'budi',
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

      expect(find.text('INISIATOR // DIGITAL RECEIPT'), findsOneWidget);
      expect(find.text('Makan Malam Bareng'), findsOneWidget);
      expect(find.text('BELUM LUNAS'), findsOneWidget);
      expect(find.text('Salin Nomor Rekening'), findsOneWidget);
      expect(find.text('Kirim Bukti Transfer via WhatsApp'), findsOneWidget);
      expect(find.text('STRUK RESMI INISIATOR'), findsOneWidget);

      // Pastikan nomor HP peserta tidak pernah dirender di Guest Webview publik.
      expect(find.textContaining('081244910021'), findsNothing);
      expect(find.textContaining('6281244910021'), findsNothing);
    });
  });

  group(
      'InisiatorApp Authenticated Shell, Beranda, Saldo, Transaksi & Anggaran',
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
      expect(find.text('INISIATOR'), findsOneWidget);
      expect(find.text('SALDO KAS (AKTIF)'), findsOneWidget);
      expect(find.text('TRANSAKSI TERBARU'), findsOneWidget);
      expect(find.text('RINGKASAN BUDGET'), findsOneWidget);
      expect(find.text('PERINGATAN SISTEM:'), findsNothing);

      final now = DateTime.now();
      final currentPeriodLabel =
          DateFormatter.formatMonthYearUpper(now.year, now.month);
      expect(find.text(currentPeriodLabel), findsWidgets);

      // Navigate to Saldo & Akun Kas
      await tester.tap(find.text('Saldo & Akun Kas'));
      await tester.pumpAndSettle();
      expect(find.text('SALDO & SUMBER DANA // LEDGER-ACC'), findsOneWidget);
      expect(find.text('BCA Kas'), findsOneWidget);

      // Open Slide-Over Drawer and enter Rp 110.000 (over 100.000 budget limit!)
      await tester.tap(find.text('+ CATAT TRANSAKSI').first);
      await tester.pumpAndSettle();
      expect(find.text('CATAT TRANSAKSI'), findsOneWidget);

      await tester.tap(find.text('+100RB'));
      await tester.pump();
      await tester.tap(find.text('+10RB'));
      await tester.pump();
      await tester.tap(find.text('SIMPAN TRANSAKSI'));
      await tester.pumpAndSettle();

      // UC-14 Overbudget Confirmation Dialog appears
      expect(find.text('PERINGATAN OVERBUDGET'), findsOneWidget);
      await tester.tap(find.text('TETAP SIMPAN'));
      await tester.pumpAndSettle();

      // Check Anggaran & Belanja shows OVERBUDGET real-time
      await tester.tap(find.text('Anggaran & Belanja'));
      await tester.pumpAndSettle();
      expect(find.text('STATUS ANGGARAN AKTIF'), findsOneWidget);
      expect(find.text('OVERBUDGET'), findsOneWidget);

      // Check Beranda now shows PERINGATAN SISTEM alert strip
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();
      expect(find.text('PERINGATAN SISTEM:'), findsOneWidget);
      expect(find.text('OVERBUDGET (110%)'), findsOneWidget);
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

      await tester.tap(find.text('Anggaran & Belanja'));
      await tester.pumpAndSettle();

      expect(find.text('BELANJA MINGGUAN'), findsOneWidget);
      expect(find.text('TERHUBUNG: MAKAN & MINUM'), findsOneWidget);

      // Quick-add item
      await tester.enterText(
        find.widgetWithText(TextField, '+ Ketik item belanja baru...'),
        'Makan Siang Kantin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Rp Estimasi'),
        '25000',
      );
      await tester.ensureVisible(find.text('SIMPAN'));
      await tester.tap(find.text('SIMPAN'));
      await tester.pumpAndSettle();

      expect(find.text('Makan Siang Kantin'), findsOneWidget);

      // Mark purchased -> opens PurchaseConfirmDialog
      await tester.ensureVisible(find.byType(BrutalistCheckbox).first);
      await tester.tap(find.byType(BrutalistCheckbox).first);
      await tester.pumpAndSettle();

      expect(find.text('CATAT PEMBELIAN'), findsOneWidget);
      await tester.tap(find.text('CATAT PEMBELIAN'));
      await tester.pumpAndSettle();

      expect(find.text('TERCATAT DI TRANSAKSI'), findsOneWidget);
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

      expect(find.text('SALDO KAS (AKTIF)'), findsOneWidget);
      expect(find.text('Anggaran'), findsOneWidget);

      await tester.tap(find.text('Anggaran'));
      await tester.pumpAndSettle();
      expect(find.text('ANGGARAN & DAFTAR BELANJA'), findsOneWidget);
      expect(find.text('STATUS ANGGARAN AKTIF'), findsOneWidget);
      expect(find.text('Kopi Susu Kampus'), findsOneWidget);

      // Navigate to Split Bill on mobile (via 'Lainnya' or drawer/bottom bar if present; let's verify Split Bill route directly on mobile too)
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
              key: 'nasgor_raka',
              name: 'Nasi Goreng Raka',
              unitPrice: 25000,
              assignedMemberKey: 'raka',
            ),
            CalculationItemInput(
              key: 'nasgor_budi',
              name: 'Nasi Goreng Budi',
              unitPrice: 25000,
              assignedMemberKey: 'budi',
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

      expect(find.text('TOTAL PIUTANG BELUM LUNAS'), findsOneWidget);
      expect(find.text('Makan Malam Bareng'), findsWidgets);
      expect(find.text('Budi Santoso'), findsAtLeastNWidgets(2));
      expect(find.text('+62 81244910021'), findsOneWidget);

      // Show QR Dialog
      await tester.ensureVisible(find.text('Tampilkan QR'));
      await tester.tap(find.text('Tampilkan QR'));
      await tester.pumpAndSettle();
      expect(find.text('QR STRUK DIGITAL TAMU'), findsOneWidget);
      await tester.tap(find.text('TUTUP'));
      await tester.pumpAndSettle();

      // Mark Budi Lunas
      await tester.ensureVisible(find.text('Lunas'));
      await tester.tap(find.text('Lunas'));
      await tester.pumpAndSettle();
      expect(find.text('2/2 LUNAS'), findsOneWidget);

      // Complete & settle split bill
      await tester.ensureVisible(find.text('Tutup Acara'));
      await tester.tap(find.text('Tutup Acara'));
      await tester.pumpAndSettle();
      expect(find.text('TUTUP ACARA & CATAT PEMASUKAN'), findsOneWidget);
      await tester.tap(find.text('TUTUP ACARA'));
      await tester.pumpAndSettle();

      expect(find.text('SELESAI & TERCATAT'), findsOneWidget);
    });

    testWidgets(
        'SplitBillFormDialog enforces single-person item assignment (bayar sendiri-sendiri, no SEMUA RATA)',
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

      await tester.tap(find.text('Split Bill'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Buat Split Bill Baru').first);
      await tester.pumpAndSettle();

      expect(find.text('BUAT SPLIT BILL BARU'), findsOneWidget);
      expect(find.text('SEMUA RATA'), findsNothing);
      expect(find.text('PEMESAN:'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Contoh: Makan Malam Bareng'),
        'Makan Siang Kantin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nama menu / item...').first,
        'Mie Ayam Bakso',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Rp Harga').first,
        '25000',
      );
      await tester.pumpAndSettle();

      // Assign item 1 to Teman 1 (not Raka Pratama)
      final friendChip = find.descendant(
        of: find.byType(InkWell),
        matching: find.text('Teman 1'),
      );
      await tester.ensureVisible(friendChip);
      await tester.tap(friendChip);
      await tester.pumpAndSettle();

      await tester.tap(find.text('SIMPAN SPLIT BILL'));
      await tester.pumpAndSettle();

      expect(store.splitBills.length, 1);
      final saved = store.splitBills.first;
      expect(saved.bill.title, 'Makan Siang Kantin');
      expect(saved.bill.totalAmount, 25000);
      final owner = saved.members.firstWhere((m) => m.name == 'Raka Pratama');
      final friend = saved.members.firstWhere((m) => m.name == 'Teman 1');
      expect(owner.amountOwed, 0);
      expect(friend.amountOwed, 25000);
      expect(saved.assignments.length, 1);
      expect(saved.assignments.first.splitBillMemberId, friend.id);
      expect(saved.assignments.first.splitRatio, 1.0);
    });

    testWidgets('SplitBillPage renders mobile two-step master-detail without overflow',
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
              key: 'kopi_raka',
              name: 'Kopi Susu Raka',
              unitPrice: 20000,
              assignedMemberKey: 'raka',
            ),
            CalculationItemInput(
              key: 'kopi_andi',
              name: 'Kopi Susu Andi',
              unitPrice: 20000,
              assignedMemberKey: 'andi',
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

      expect(find.text('← KEMBALI KE DAFTAR'), findsOneWidget);
      expect(find.text('Andi Wijaya'), findsAtLeastNWidgets(2));
      await tester.tap(find.text('← KEMBALI KE DAFTAR'));
      await tester.pumpAndSettle();
      expect(find.text('← KEMBALI KE DAFTAR'), findsNothing);
    });

    testWidgets(
        'LanggananLaporanPage shows H-3 alert on Beranda, pays subscription, switches tabs, and exports CSV without overflow',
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

      // Beranda displays H-3 subscription reminder & system alert strip
      expect(find.text('PERINGATAN SISTEM:'), findsOneWidget);
      expect(find.text('WiFi Kosan'), findsOneWidget);
      expect(find.text('H-2'), findsOneWidget);

      // Navigate to Langganan
      await tester.tap(find.text('Langganan'));
      await tester.pumpAndSettle();

      expect(find.text('LANGGANAN BERKALA (RECURRING)'), findsOneWidget);
      expect(find.text('LAPORAN KEUANGAN & ANALITIK'), findsOneWidget);
      expect(find.text('H-2 JATUH TEMPO'), findsOneWidget);

      // Pay subscription via dialog
      await tester.ensureVisible(find.text('Bayar Sekarang'));
      await tester.tap(find.text('Bayar Sekarang'));
      await tester.pumpAndSettle();
      expect(find.text('KONFIRMASI BAYAR LANGGANAN'), findsOneWidget);
      await tester.tap(find.text('KONFIRMASI BAYAR'));
      await tester.pumpAndSettle();

      expect(find.text('1 Layanan'), findsWidgets);

      // Export CSV opens CSV dialog with summary
      await tester.ensureVisible(find.text('Ekspor CSV'));
      await tester.tap(find.text('Ekspor CSV'));
      await tester.pumpAndSettle();
      expect(find.text('EKSPOR CSV LAPORAN'), findsOneWidget);
      await tester.tap(find.text('TUTUP'));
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

      expect(find.text('LANGGANAN BERKALA (RECURRING)'), findsOneWidget);
      expect(find.text('Spotify Student'), findsWidgets);

      await tester.tap(find.text('LAPORAN & ANALITIK'));
      await tester.pumpAndSettle();
      expect(find.text('ARUS KAS MINGGUAN'), findsOneWidget);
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
                key: 'sate_raka',
                name: 'Sate Ayam Raka',
                unitPrice: 30000,
                assignedMemberKey: 'raka',
              ),
              CalculationItemInput(
                key: 'sate_budi',
                name: 'Sate Ayam Budi',
                unitPrice: 30000,
                assignedMemberKey: 'budi',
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
          .map((box) => (box.child! as Container).color)
          .toList();

      expect(coloredBoxes, [
        AppColors.safeGreen,
        AppColors.warningAmber,
        AppColors.dangerRed,
      ]);
    });
  });
}
