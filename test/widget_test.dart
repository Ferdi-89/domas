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
import 'package:inisiator/features/split_bills/application/split_bills_providers.dart';
import 'package:inisiator/features/split_bills/domain/bill_calculation_service.dart';
import 'package:inisiator/features/split_bills/domain/split_bills_repository.dart';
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

    testWidgets('allows public /guest/bill/:token route without login',
        (tester) async {
      final repo = FakeAuthRepository();
      addTearDown(repo.dispose);

      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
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

      expect(find.text('Struk Digital Tamu (Read-Only)'), findsOneWidget);
      expect(find.text('Token struk: token-tamu-001'), findsOneWidget);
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
          ],
          child: const InisiatorApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Split Bill'));
      await tester.pumpAndSettle();

      expect(find.text('TOTAL PIUTANG BELUM LUNAS'), findsOneWidget);
      expect(find.text('Makan Malam Bareng'), findsWidgets);
      expect(find.text('Budi Santoso'), findsOneWidget);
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
      expect(find.text('Andi Wijaya'), findsOneWidget);
      await tester.tap(find.text('← KEMBALI KE DAFTAR'));
      await tester.pumpAndSettle();
      expect(find.text('← KEMBALI KE DAFTAR'), findsNothing);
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
