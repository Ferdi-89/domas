import 'package:domas/core/errors/app_failure.dart';
import 'package:domas/features/accounts/domain/cash_account.dart';
import 'package:domas/features/notifications/application/notification_ingestor.dart';
import 'package:domas/features/notifications/domain/notification_parser.dart';
import 'package:domas/features/transactions/domain/ledger_transaction.dart';
import 'package:domas/features/transactions/domain/transactions_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordedTx {
  const _RecordedTx(this.params);
  final Map<String, Object?> params;
}

class _FakeRepo implements TransactionsRepository {
  final List<_RecordedTx> recorded = [];
  final Set<String> existingRefs = <String>{};
  Object? errorOnRecord;

  @override
  Future<bool> transactionExistsWithReference({
    required TransactionSource source,
    required String referenceId,
  }) async =>
      existingRefs.contains(referenceId);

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
    final err = errorOnRecord;
    if (err != null) throw err;
    recorded.add(_RecordedTx({
      'categoryId': categoryId,
      'type': type,
      'amount': amount,
      'description': description,
      'accountId': accountId,
      'source': source,
      'referenceId': referenceId,
    }));
    if (referenceId != null) existingRefs.add(referenceId);
    return LedgerTransaction(
      id: recorded.length,
      userId: 'u1',
      categoryId: categoryId,
      accountId: accountId,
      type: type,
      amount: amount,
      transactionDate: transactionDate,
      description: description,
      source: source,
      referenceId: referenceId,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} tidak dipakai test');
}

void main() {
  final now = DateTime(2026, 11, 23, 14, 30);

  const categories = <TransactionCategory>[
    TransactionCategory(id: 1, name: 'Makan', type: TransactionType.expense),
    TransactionCategory(
      id: 2,
      name: 'Transportasi',
      type: TransactionType.expense,
    ),
    TransactionCategory(
      id: 3,
      name: 'Pengeluaran Lainnya',
      type: TransactionType.expense,
    ),
    TransactionCategory(
      id: 4,
      name: 'Pemasukan Lainnya',
      type: TransactionType.income,
    ),
  ];

  const accounts = <CashAccount>[
    CashAccount(
      id: 10,
      userId: 'u1',
      name: 'BRImo',
      type: AccountType.bank,
      balance: 100000,
    ),
    CashAccount(
      id: 11,
      userId: 'u1',
      name: 'GoPay',
      type: AccountType.eWallet,
      balance: 1000,
    ),
  ];

  NotificationIngestor makeIngestor(
    _FakeRepo repo, {
    Set<String> wallets = const {'brimo', 'gopay', 'dana', 'shopeepay'},
    Set<String>? seen,
  }) {
    return NotificationIngestor(
      repository: repo,
      categories: categories,
      accounts: accounts,
      enabledWalletIds: wallets,
      seenHashes: seen,
    );
  }

  test('records income with mapped account, category, source, dedup ref', () async {
    final repo = _FakeRepo();
    final ingestor = makeIngestor(repo);

    final outcome = await ingestor.ingest(
      RawFinanceNotification(
        packageName: 'id.co.bri.brimo',
        title: 'BRImo',
        text: 'Dana Rp10.000 masuk ke rekening 160301010540530.',
        postedAt: now,
      ),
    );

    expect(outcome, IngestOutcome.recorded);
    expect(repo.recorded, hasLength(1));
    final tx = repo.recorded.single.params;
    expect(tx['accountId'], 10); // BRImo
    expect(tx['categoryId'], 4); // Pemasukan Lainnya
    expect(tx['source'], TransactionSource.notification);
    expect(tx['referenceId'], isA<String>());
    expect((tx['referenceId'] as String), startsWith('nf_brimo_income_10000_'));
    expect(tx['amount'], 10000.0);
  });

  test('expense with insufficient account balance recorded without account', () async {
    final repo = _FakeRepo();
    final ingestor = makeIngestor(repo);

    final outcome = await ingestor.ingest(
      RawFinanceNotification(
        packageName: 'com.gojek.gopay',
        title: 'GoPay',
        text: 'Pembayaran di Indomaret sebesar Rp22.000 berhasil.',
        postedAt: now,
      ),
    );

    expect(outcome, IngestOutcome.recorded);
    final tx = repo.recorded.single.params;
    expect(tx['categoryId'], 1); // Makan (Indomaret)
    expect(tx['accountId'], isNull); // saldo GoPay 1.000 < 22.000
  });

  test('duplicate within 2 minutes recorded once', () async {
    final repo = _FakeRepo();
    final ingestor = makeIngestor(repo);
    final raw = RawFinanceNotification(
      packageName: 'id.dana',
      title: 'DANA',
      text: 'Pembayaran berhasil Rp15.000 di Alfamart.',
      postedAt: now,
    );

    expect(await ingestor.ingest(raw), IngestOutcome.recorded);
    final dup = RawFinanceNotification(
      packageName: 'id.dana',
      title: 'DANA',
      text: 'Pembayaran berhasil Rp15.000 di Alfamart.',
      postedAt: now.add(const Duration(seconds: 25)),
    );
    expect(await ingestor.ingest(dup), IngestOutcome.duplicate);
    expect(repo.recorded, hasLength(1));
  });

  test('promo and disabled wallet are skipped', () async {
    final repo = _FakeRepo();
    final ingestor = makeIngestor(repo, wallets: {'brimo'});

    final promo = await ingestor.ingest(
      RawFinanceNotification(
        packageName: 'id.co.bri.brimo',
        title: 'Promo BRI',
        text: 'Cashback hingga Rp50.000! Klaim sekarang.',
        postedAt: now,
      ),
    );
    final disabledDana = await ingestor.ingest(
      RawFinanceNotification(
        packageName: 'id.dana',
        title: 'DANA',
        text: 'Kamu berhasil kirim uang Rp75.000 ke Raka.',
        postedAt: now,
      ),
    );

    expect(promo, IngestOutcome.skipped);
    expect(disabledDana, IngestOutcome.skipped);
    expect(repo.recorded, isEmpty);
  });

  test('treats structured 23505 AppFailure as duplicate and caches hash', () async {
    final repo = _FakeRepo()
      ..errorOnRecord = const ValidationFailure(
        'Data duplikat terdeteksi untuk kombinasi yang sudah ada.',
        code: '23505',
      );
    final seen = <String>{};
    final ingestor = makeIngestor(repo, seen: seen);

    final outcome = await ingestor.ingest(
      RawFinanceNotification(
        packageName: 'id.co.bri.brimo',
        title: 'BRImo',
        text: 'Dana Rp10.000 masuk ke rekening 160301010540530.',
        postedAt: now,
      ),
    );

    expect(outcome, IngestOutcome.duplicate);
    expect(seen, hasLength(1));
    expect(repo.recorded, isEmpty);
  });

  test('skips when no category matches transaction type', () async {
    final repo = _FakeRepo();
    final ingestor = NotificationIngestor(
      repository: repo,
      categories: const [
        TransactionCategory(
          id: 1,
          name: 'Makan',
          type: TransactionType.expense,
        ),
      ],
      accounts: accounts,
      enabledWalletIds: const {'brimo'},
    );

    final outcome = await ingestor.ingest(
      RawFinanceNotification(
        packageName: 'id.co.bri.brimo',
        title: 'BRImo',
        text: 'Dana Rp10.000 masuk ke rekening 160301010540530.',
        postedAt: now,
      ),
    );

    expect(outcome, IngestOutcome.skipped);
    expect(repo.recorded, isEmpty);
  });
}
