import '../../../core/errors/app_failure.dart';
import '../../accounts/domain/cash_account.dart';
import '../../transactions/domain/ledger_transaction.dart';
import '../../transactions/domain/transactions_repository.dart';
import '../domain/notification_parser.dart';

enum IngestOutcome { recorded, skipped, duplicate }

/// Adapter parse → pencatatan transaksi DOMAS.
///
/// Memetakan kunci wallet parser ke akun kas aktif berdasarkan nama akun,
/// dan kunci kategori parser ke kategori DOMAS bertipe sama (dicocokkan
/// dari nama), lalu mencatat lewat [TransactionsRepository] dengan
/// `source = notification` dan `referenceId = dedupHash` parser.
class NotificationIngestor {
  NotificationIngestor({
    required this.repository,
    required this.categories,
    required this.accounts,
    required this.enabledWalletIds,
    Set<String>? seenHashes,
  })  : _seenHashes = seenHashes ?? <String>{};

  final TransactionsRepository repository;
  final List<TransactionCategory> categories;
  final List<CashAccount> accounts;
  final Set<String> enabledWalletIds;
  final Set<String> _seenHashes;

  static const Map<String, List<String>> _walletAliases = {
    'brimo': ['brimo', 'bri'],
    'gopay': ['gopay'],
    'dana': ['dana'],
    'shopeepay': ['shopeepay', 'shopee'],
  };

  static const Map<String, List<String>> _categoryKeywords = {
    'food': ['makan', 'food', 'minum'],
    'transport': ['transport', 'ojek', 'kendaraan'],
    'kost': ['kos', 'kost', 'kontrakan'],
    'campus': ['kuliah', 'kampus', 'pendidikan', 'spp', 'ukt', 'buku'],
    'cashback': ['cashback'],
    'scholarship': ['beasiswa'],
    'other_in': ['lainnya', 'other'],
    'other_out': ['lainnya', 'other'],
  };

  /// Mencoba mencatat satu notifikasi mentah.
  /// Mengembalikan [IngestOutcome.skipped] bila parser menolak
  /// (promo/OTP/tanpa nominal/wallet nonaktif/tidak ada kategori cocok).
  Future<IngestOutcome> ingest(RawFinanceNotification raw) async {
    final parsed = FinanceNotificationParser.parse(
      raw,
      enabledWalletIds: enabledWalletIds,
    );
    if (parsed == null) return IngestOutcome.skipped;

    if (_seenHashes.contains(parsed.dedupHash)) {
      return IngestOutcome.duplicate;
    }
    final exists = await repository.transactionExistsWithReference(
      source: TransactionSource.notification,
      referenceId: parsed.dedupHash,
    );
    if (exists) {
      _seenHashes.add(parsed.dedupHash);
      return IngestOutcome.duplicate;
    }

    final category = mapCategory(parsed.categoryKey, parsed.type);
    if (category == null) return IngestOutcome.skipped;

    final account = _mapAccountFor(parsed);

    try {
      await repository.recordTransaction(
        categoryId: category.id,
        type: parsed.type,
        amount: parsed.amount.toDouble(),
        transactionDate: parsed.postedAt,
        description: parsed.description,
        accountId: account?.id,
        source: TransactionSource.notification,
        referenceId: parsed.dedupHash,
      );
    } catch (error) {
      // Jaring pengaman unique index parsial (user_id, reference_id)
      // untuk source='notification' di Postgres (kode SQLSTATE 23505).
      if ((error is AppFailure && error.code == '23505') ||
          error.toString().contains('23505') ||
          error.toString().toLowerCase().contains('duplicate key')) {
        _seenHashes.add(parsed.dedupHash);
        return IngestOutcome.duplicate;
      }
      rethrow;
    }

    _seenHashes.add(parsed.dedupHash);
    return IngestOutcome.recorded;
  }

  /// Memetakan kunci kategori parser ke kategori DOMAS.
  /// Mengutamakan kecocokan nama, lalu kategori bertipe sama yang
  /// mengandung “lainnya”, lalu kategori pertama bertipe sama.
  TransactionCategory? mapCategory(String categoryKey, TransactionType type) {
    final sameType =
        categories.where((c) => c.type == type).toList(growable: false);
    if (sameType.isEmpty) return null;

    final keywords = _categoryKeywords[categoryKey] ?? const <String>[];
    for (final keyword in keywords) {
      for (final category in sameType) {
        if (category.name.toLowerCase().contains(keyword)) {
          return category;
        }
      }
    }
    for (final category in sameType) {
      if (category.name.toLowerCase().contains('lainnya')) return category;
    }
    return sameType.first;
  }

  CashAccount? _mapAccountFor(ParsedFinanceNotification parsed) {
    final aliases = _walletAliases[parsed.walletId] ?? [parsed.walletId];
    CashAccount? match;
    for (final alias in aliases) {
      match = accounts.where((a) {
        if (!a.isActive) return false;
        final name = a.name.toLowerCase();
        return name == alias || name.contains(alias);
      }).firstOrNull;
      if (match != null) break;
    }
    if (match == null) return null;
    // Expense yang saldonya tidak mencukupi akan ditolak RPC
    // (record_transaction_with_account). Catat tanpa akun agar
    // transaksinya tidak hilang; pengguna bisa mengeditnya manual.
    if (parsed.type == TransactionType.expense &&
        match.balance < parsed.amount) {
      return null;
    }
    return match;
  }
}
